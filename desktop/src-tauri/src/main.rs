mod ssh;

use serde_json::Value;
use tauri::{Manager, State, WindowEvent};
use tauri_plugin_window_state::{AppHandleExt, StateFlags};

/// The server to read, as USER@HOST or a name from ~/.ssh/config.
struct Host(String);

#[tauri::command]
async fn read_report(host: State<'_, Host>) -> Result<Value, String> {
    let output = ssh::read_report(&host.0).await?;
    serde_json::from_slice(&output)
        .map_err(|_| "The server sent a report this widget can't read".into())
}

fn main() {
    // Wayland doesn't let an app place its window or keep it below the others. X11 does,
    // and both GNOME and KDE run X11 apps on Wayland.
    // SAFETY: nothing else is running yet that could read the environment.
    #[cfg(target_os = "linux")]
    unsafe {
        std::env::set_var("GDK_BACKEND", "x11");
    }

    let Ok(host) = std::env::var("HOMELAB_HOST") else {
        eprintln!("Set HOMELAB_HOST to the server, such as HOMELAB_HOST=user@server");
        std::process::exit(1);
    };
    tauri::Builder::default()
        .plugin(tauri_plugin_window_state::Builder::new().with_state_flags(StateFlags::POSITION).build())
        .setup(|app| {
            // Tauri ignores alwaysOnBottom in its config file, because it then applies alwaysOnTop.
            app.get_webview_window("main").unwrap().set_always_on_bottom(true)?;
            Ok(())
        })
        .on_window_event(|window, event| {
            // Logging out ends the widget without notice, so the position can't wait for the exit.
            if let WindowEvent::Moved(_) = event {
                let _ = window.app_handle().save_window_state(StateFlags::POSITION);
            }
        })
        .manage(Host(host))
        .invoke_handler(tauri::generate_handler![read_report])
        .run(tauri::generate_context!())
        .expect("the widget couldn't start");
}
