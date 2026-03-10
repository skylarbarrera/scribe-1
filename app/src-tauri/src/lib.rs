mod commands;
mod tray;

use std::time::Duration;

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    tauri::Builder::default()
        .plugin(tauri_plugin_opener::init())
        .plugin(tauri_plugin_dialog::init())
        .plugin(tauri_plugin_positioner::init())
        .invoke_handler(tauri::generate_handler![commands::check_server_health])
        .setup(|app| {
            // macOS: hide dock icon, tray-only app
            #[cfg(target_os = "macos")]
            app.set_activation_policy(tauri::ActivationPolicy::Accessory);

            tray::create_tray(app.handle())?;

            // Background health polling (every 3s)
            let handle = app.handle().clone();
            tauri::async_runtime::spawn(async move {
                loop {
                    poll_health(&handle).await;
                    tokio::time::sleep(Duration::from_secs(3)).await;
                }
            });

            Ok(())
        })
        .on_window_event(|window, event| {
            // Close hides the window instead of quitting
            if let tauri::WindowEvent::CloseRequested { api, .. } = event {
                api.prevent_close();
                let _ = window.hide();
            }
        })
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}

async fn poll_health(app: &tauri::AppHandle) {
    let client = reqwest::Client::new();
    match client
        .get("http://127.0.0.1:7331/health")
        .timeout(Duration::from_secs(2))
        .send()
        .await
    {
        Ok(resp) => {
            if let Ok(body) = resp.json::<serde_json::Value>().await {
                let recording = body["recording"].as_bool().unwrap_or(false);
                tray::update_recording_state(app, recording);
            }
        }
        Err(_) => {
            // Server offline — ensure recording shows as stopped
            tray::update_recording_state(app, false);
        }
    }
}
