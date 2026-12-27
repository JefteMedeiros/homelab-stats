mod ssh;

use serde_json::Value;
use tauri::State;

/// The server to read, as USER@HOST or a name from ~/.ssh/config.
struct Host(String);

#[tauri::command]
async fn read_report(host: State<'_, Host>) -> Result<Value, String> {
    let output = ssh::read_report(&host.0).await?;
    serde_json::from_slice(&output)
        .map_err(|_| "The server sent a report this widget can't read".into())
}

fn main() {
    let Ok(host) = std::env::var("HOMELAB_HOST") else {
        eprintln!("Set HOMELAB_HOST to the server, such as HOMELAB_HOST=user@server");
        std::process::exit(1);
    };
    tauri::Builder::default()
        .manage(Host(host))
        .invoke_handler(tauri::generate_handler![read_report])
        .run(tauri::generate_context!())
        .expect("the widget couldn't start");
}
