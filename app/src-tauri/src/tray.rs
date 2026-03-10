use std::sync::Mutex;

use tauri::{
    image::Image,
    menu::{MenuBuilder, MenuItemBuilder, PredefinedMenuItem},
    tray::TrayIconBuilder,
    AppHandle, Manager,
};

pub struct TrayState {
    pub recording: bool,
    pub auth_email: Option<String>,
    pub start_item: tauri::menu::MenuItem<tauri::Wry>,
    pub stop_item: tauri::menu::MenuItem<tauri::Wry>,
    pub auth_item: tauri::menu::MenuItem<tauri::Wry>,
}

pub fn create_tray(app: &AppHandle) -> tauri::Result<()> {
    let start_item = MenuItemBuilder::with_id("start", "⏺ Start Recording").build(app)?;
    let stop_item = MenuItemBuilder::with_id("stop", "■ Stop Recording")
        .enabled(false)
        .build(app)?;
    let auth_item = MenuItemBuilder::with_id("auth", "○ Login")
        .enabled(false)
        .build(app)?;
    let settings_item = MenuItemBuilder::with_id("settings", "⚙ Settings...").build(app)?;
    let quit_item = MenuItemBuilder::with_id("quit", "Quit Scribe").build(app)?;

    let menu = MenuBuilder::new(app)
        .item(&start_item)
        .item(&stop_item)
        .item(&PredefinedMenuItem::separator(app)?)
        .item(&auth_item)
        .item(&settings_item)
        .item(&PredefinedMenuItem::separator(app)?)
        .item(&quit_item)
        .build()?;

    let icon = Image::from_path("icons/tray-icon.png").unwrap_or_else(|_| {
        Image::from_bytes(include_bytes!("../icons/tray-icon.png"))
            .expect("failed to load embedded tray icon")
    });

    TrayIconBuilder::with_id("main")
        .icon(icon)
        .icon_as_template(true)
        .menu(&menu)
        .on_menu_event(handle_menu_event)
        .build(app)?;

    app.manage(Mutex::new(TrayState {
        recording: false,
        auth_email: None,
        start_item,
        stop_item,
        auth_item,
    }));

    Ok(())
}

fn handle_menu_event(app: &AppHandle, event: tauri::menu::MenuEvent) {
    match event.id().as_ref() {
        "start" => {
            let app = app.clone();
            tauri::async_runtime::spawn(async move {
                start_recording(&app).await;
            });
        }
        "stop" => {
            let app = app.clone();
            tauri::async_runtime::spawn(async move {
                stop_recording(&app).await;
            });
        }
        "settings" => {
            show_or_create_window(app);
        }
        "quit" => {
            app.exit(0);
        }
        _ => {}
    }
}

async fn start_recording(app: &AppHandle) {
    let client = reqwest::Client::new();
    match client
        .post("http://127.0.0.1:7331/record/start")
        .json(&serde_json::json!({}))
        .send()
        .await
    {
        Ok(resp) if resp.status().is_success() => {
            update_recording_state(app, true);
        }
        Ok(resp) => {
            eprintln!("start recording failed: {}", resp.status());
        }
        Err(e) => {
            eprintln!("start recording error: {e}");
        }
    }
}

async fn stop_recording(app: &AppHandle) {
    let client = reqwest::Client::new();
    match client
        .post("http://127.0.0.1:7331/record/stop")
        .send()
        .await
    {
        Ok(resp) if resp.status().is_success() => {
            update_recording_state(app, false);
        }
        Ok(resp) => {
            eprintln!("stop recording failed: {}", resp.status());
        }
        Err(e) => {
            eprintln!("stop recording error: {e}");
        }
    }
}

pub fn update_recording_state(app: &AppHandle, recording: bool) {
    if let Some(state) = app.try_state::<Mutex<TrayState>>() {
        if let Ok(mut s) = state.lock() {
            s.recording = recording;
            let _ = s.start_item.set_enabled(!recording);
            let _ = s.stop_item.set_enabled(recording);
        }
    }

    // Swap tray icon
    if let Some(tray) = app.tray_by_id("main") {
        let icon_bytes: &[u8] = if recording {
            include_bytes!("../icons/tray-icon-recording.png")
        } else {
            include_bytes!("../icons/tray-icon.png")
        };
        if let Ok(icon) = Image::from_bytes(icon_bytes) {
            let _ = tray.set_icon(Some(icon));
            let _ = tray.set_icon_as_template(!recording);
        }
    }
}

pub fn update_auth_state(app: &AppHandle, email: Option<String>) {
    if let Some(state) = app.try_state::<Mutex<TrayState>>() {
        if let Ok(mut s) = state.lock() {
            s.auth_email = email.clone();
            let text = match &email {
                Some(e) => format!("✓ {e}"),
                None => "○ Login".to_string(),
            };
            let _ = s.auth_item.set_text(&text);
        }
    }
}

fn show_or_create_window(app: &AppHandle) {
    if let Some(window) = app.get_webview_window("settings") {
        let _ = window.show();
        let _ = window.set_focus();
    }
}
