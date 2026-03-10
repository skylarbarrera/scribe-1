use serde::Serialize;

#[derive(Serialize)]
pub struct HealthStatus {
    pub online: bool,
    pub recording: bool,
}

#[tauri::command]
pub async fn check_server_health() -> HealthStatus {
    let client = reqwest::Client::new();
    match client
        .get("http://127.0.0.1:7331/health")
        .timeout(std::time::Duration::from_secs(2))
        .send()
        .await
    {
        Ok(resp) => {
            if let Ok(body) = resp.json::<serde_json::Value>().await {
                HealthStatus {
                    online: true,
                    recording: body["recording"].as_bool().unwrap_or(false),
                }
            } else {
                HealthStatus {
                    online: true,
                    recording: false,
                }
            }
        }
        Err(_) => HealthStatus {
            online: false,
            recording: false,
        },
    }
}
