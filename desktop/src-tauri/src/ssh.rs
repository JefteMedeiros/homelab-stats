//! Talks to the server through the system's own `ssh`, so ~/.ssh/config and
//! Tailscale names work as they do in a terminal.

use std::{path::Path, process::Stdio, time::Duration};
use tokio::{io::AsyncWriteExt, process::Command, time::timeout};

const REPORT: &str = "cat /run/homelab-stats/report.json";
const TIMEOUT: Duration = Duration::from_secs(20);
/// Holds the password for the moment that ssh asks this same program for it.
pub const PASSWORD_VARIABLE: &str = "HOMELAB_STATS_PASSWORD";

const READ_OPTIONS: &[&str] = &[
    "BatchMode=yes", // Fail instead of waiting for a password nobody can type.
    "IdentitiesOnly=yes",
    // Keep one connection open between readings instead of signing in every time.
    "ControlMaster=auto",
    "ControlPath=~/.ssh/homelab-%C",
    "ControlPersist=60",
    // Notice within seconds that the connection died, such as after the computer sleeps.
    "ServerAliveInterval=4",
    "ServerAliveCountMax=2",
];

const INSTALL_OPTIONS: &[&str] = &[
    "StrictHostKeyChecking=accept-new", // Trust a new server, but never one whose key changed.
    "NumberOfPasswordPrompts=1",
    "ControlPath=none",
];

/// Creates the key pair that only this widget uses, unless it exists.
pub async fn create_key(key: &Path) -> Result<(), String> {
    if key.exists() {
        return Ok(());
    }
    let mut command = Command::new("ssh-keygen");
    command.args(["-q", "-t", "ed25519", "-N", "", "-C", "homelab-stats", "-f"]).arg(key);
    run(command, "").await.map(drop)
}

/// Lets the key read the report, and do nothing else, on the server. Signs in with the
/// password, or with the keys this computer already has if the password is empty.
pub async fn install_key(host: &str, password: &str, key: &Path) -> Result<(), String> {
    let public = std::fs::read_to_string(key.with_extension("pub")).map_err(|e| e.to_string())?;
    let entry = format!("restrict,command=\"{REPORT}\" {}", public.trim());
    let script = format!(
        r#"set -eu
umask 077
mkdir -p ~/.ssh
cd ~/.ssh
touch authorized_keys
grep -qxF '{entry}' authorized_keys && exit
[ -z "$(tail -c 1 authorized_keys)" ] || echo >> authorized_keys
echo '{entry}' >> authorized_keys
"#
    );

    let mut command = ssh(INSTALL_OPTIONS);
    if password.is_empty() {
        command.args(["-o", "BatchMode=yes"]);
    } else {
        let this_program = std::env::current_exe().map_err(|e| e.to_string())?;
        command
            .env("SSH_ASKPASS", this_program)
            .env("SSH_ASKPASS_REQUIRE", "force")
            .env(PASSWORD_VARIABLE, password);
    }
    command.args(["--", host, "sh"]);
    run(command, &script).await.map(drop).map_err(|error| {
        match (error.contains("Permission denied"), password.is_empty()) {
            (true, true) => "The server needs your password".into(),
            (true, false) => "The server didn't accept the password".into(),
            _ => error,
        }
    })
}

/// Asks for no command, because the server runs the one that belongs to the key.
pub async fn read_report(host: &str, key: &Path) -> Result<Vec<u8>, String> {
    let mut command = ssh(READ_OPTIONS);
    command.arg("-i").arg(key).args(["--", host]);
    run(command, "").await
}

fn ssh(options: &[&str]) -> Command {
    let mut command = Command::new("ssh");
    command.args(["-T", "-o", "ConnectTimeout=6"]);
    for option in options {
        command.args(["-o", option]);
    }
    command
}

async fn run(mut command: Command, input: &str) -> Result<Vec<u8>, String> {
    let work = async {
        let mut child = command
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .kill_on_drop(true)
            .spawn()?;
        // Fails when the program ended early. Its own error says more.
        let _ = child.stdin.take().unwrap().write_all(input.as_bytes()).await;
        child.wait_with_output().await
    };
    let output = timeout(TIMEOUT, work)
        .await
        .map_err(|_| "The server took too long to answer")?
        .map_err(|error| format!("Couldn't run ssh: {error}"))?;
    if output.status.success() {
        return Ok(output.stdout);
    }
    let errors = String::from_utf8_lossy(&output.stderr);
    if errors.contains("report.json") {
        return Err("The collector isn't running on the server".into());
    }
    Err(errors.lines().last().unwrap_or("ssh failed").into())
}
