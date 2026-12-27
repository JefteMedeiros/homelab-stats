//! Installs the collector on the server. The widget carries a copy of it.

const FILES: &[(&str, &str)] = &[
    ("install.sh", include_str!("../../../collector/install.sh")),
    ("homelab-stats.service", include_str!("../../../collector/homelab-stats.service")),
    ("homelab_stats/__init__.py", include_str!("../../../collector/homelab_stats/__init__.py")),
    ("homelab_stats/__main__.py", include_str!("../../../collector/homelab_stats/__main__.py")),
    ("homelab_stats/report.py", include_str!("../../../collector/homelab_stats/report.py")),
    ("homelab_stats/sensors.py", include_str!("../../../collector/homelab_stats/sensors.py")),
];

/// The script to run on the server. It reaches the server's shell through standard input,
/// so the password never shows up in a list of processes.
pub fn install_script(password: &str) -> String {
    let mut script = String::from(
        r#"set -eu
umask 022
export LC_ALL=C
folder=$(mktemp -d)
trap 'rm -rf "$folder"' EXIT
cd "$folder"
mkdir homelab_stats
"#,
    );
    for (name, content) in FILES {
        script += &format!("printf %s {} > {name}\n", quote(content));
    }
    script += &format!("printf '%s\\n' {} | sudo -S -p '' sh install.sh\n", quote(password));
    script
}

fn quote(text: &str) -> String {
    format!("'{}'", text.replace('\'', r"'\''"))
}
