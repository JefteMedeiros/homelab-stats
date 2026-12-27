mod collector;
mod desktop;
mod outline;
mod ssh;

use serde_json::Value;
use std::{fs, path::PathBuf};
use tauri::{AppHandle, Manager, WebviewWindow};
use tauri_plugin_autostart::ManagerExt;
use tauri_plugin_window_state::{AppHandleExt, StateFlags};

/// The files this widget keeps: its SSH key, and the server's address after the setup.
struct Files {
    key: PathBuf,
    server: PathBuf,
}

impl Files {
    fn new(app: &AppHandle) -> Result<Self, String> {
        let folder = app.path().app_config_dir().map_err(|e| e.to_string())?;
        fs::create_dir_all(&folder).map_err(|e| e.to_string())?;
        Ok(Self { key: folder.join("id_ed25519"), server: folder.join("server") })
    }
}

#[tauri::command]
fn server(app: AppHandle) -> Result<Option<String>, String> {
    Ok(fs::read_to_string(Files::new(&app)?.server).ok())
}

/// Sets up the server, as USER@HOST or a name from ~/.ssh/config. The password is never saved.
/// Returns false, and doesn't finish, if the server still needs the collector.
#[tauri::command]
async fn connect(app: AppHandle, window: WebviewWindow, host: String, password: String) -> Result<bool, String> {
    let files = Files::new(&app)?;
    ssh::create_key(&files.key).await?;
    ssh::install_key(&host, &password, &files.key).await?;
    match ssh::read_report(&host, &files.key).await {
        Err(error) if error == ssh::NO_COLLECTOR => return Ok(false),
        result => result?,
    };
    fs::write(&files.server, &host).map_err(|e| e.to_string())?;

    if !tauri::is_dev() {
        app.autolaunch().enable().map_err(|e| e.to_string())?;
    }
    desktop::settle(&window).map_err(|e| e.to_string())?;
    Ok(true)
}

#[tauri::command]
async fn install_collector(host: String, password: String) -> Result<(), String> {
    ssh::install_collector(&host, &password).await
}

#[tauri::command]
async fn read_report(app: AppHandle) -> Result<Value, String> {
    let files = Files::new(&app)?;
    let host = fs::read_to_string(&files.server).map_err(|e| e.to_string())?;
    let output = ssh::read_report(&host, &files.key).await?;
    serde_json::from_slice(&output).map_err(|_| "The server sent a report this widget can't read".into())
}

#[tauri::command]
fn apple_widgets() -> Vec<desktop::Frame> {
    desktop::apple_widgets()
}

#[tauri::command]
fn show_outline(window: WebviewWindow, x: f64, y: f64) {
    outline::show(&window, x, y);
}

#[tauri::command]
fn hide_outline() {
    outline::hide();
}

/// Called after every move, because logging out ends the widget without notice.
#[tauri::command]
fn save_position(app: AppHandle) -> Result<(), String> {
    app.save_window_state(StateFlags::POSITION).map_err(|e| e.to_string())
}

#[tauri::command]
fn quit(app: AppHandle) {
    app.exit(0);
}

fn main() {
    // During the setup, ssh runs this program again to ask for the password.
    if let Ok(password) = std::env::var(ssh::PASSWORD_VARIABLE) {
        println!("{password}");
        return;
    }

    // Wayland doesn't let an app place its window or keep it below the others. X11 does,
    // and both GNOME and KDE run X11 apps on Wayland.
    // SAFETY: nothing else is running yet that could read the environment.
    #[cfg(target_os = "linux")]
    unsafe {
        std::env::set_var("GDK_BACKEND", "x11");
    }

    tauri::Builder::default()
        .plugin(tauri_plugin_window_state::Builder::new().with_state_flags(StateFlags::POSITION).build())
        .plugin(tauri_plugin_autostart::Builder::new().build())
        .setup(|app| {
            // Keeps the widget out of the Dock.
            #[cfg(target_os = "macos")]
            app.set_activation_policy(tauri::ActivationPolicy::Accessory);

            outline::create();

            // The window starts hidden, because some desktops add a title bar to one that is
            // visible before Tauri removes it.
            let main = app.get_webview_window("main").unwrap();
            main.show()?;
            // The setup is a normal window, so that it opens above the others.
            if Files::new(app.handle())?.server.exists() {
                desktop::settle(&main)?;
            }
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            server,
            connect,
            install_collector,
            read_report,
            apple_widgets,
            show_outline,
            hide_outline,
            save_position,
            quit
        ])
        .run(tauri::generate_context!())
        .expect("the widget couldn't start");
}
