//! Reads the report through the system's own `ssh`, so it uses the keys, the
//! ~/.ssh/config and the Tailscale names that already work in a terminal.

use std::{process::Stdio, time::Duration};
use tokio::{process::Command, time::timeout};

const REPORT: &str = "cat /run/homelab-stats/report.json";
const TIMEOUT: Duration = Duration::from_secs(20);

const OPTIONS: &[&str] = &[
    "BatchMode=yes", // Fail instead of waiting for a password nobody can type.
    "ConnectTimeout=6",
    // Keep one connection open between readings instead of signing in every time.
    "ControlMaster=auto",
    "ControlPath=~/.ssh/hw-%C",
    "ControlPersist=60",
    // Notice within seconds that the connection died, such as after the computer sleeps.
    "ServerAliveInterval=4",
    "ServerAliveCountMax=2",
];

pub async fn read_report(host: &str) -> Result<Vec<u8>, String> {
    let mut command = Command::new("ssh");
    command.arg("-T").stdin(Stdio::null()).kill_on_drop(true);
    for option in OPTIONS {
        command.args(["-o", option]);
    }
    command.args(["--", host, REPORT]);

    let output = timeout(TIMEOUT, command.output())
        .await
        .map_err(|_| "The server took too long to answer")?
        .map_err(|error| format!("Couldn't run ssh: {error}"))?;
    if output.status.success() {
        return Ok(output.stdout);
    }
    let errors = String::from_utf8_lossy(&output.stderr);
    Err(errors.lines().last().unwrap_or("ssh failed").into())
}
