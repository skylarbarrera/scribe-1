import { useEffect, useState } from "react";
import { getHealth } from "../lib/api";

interface ServerState {
  online: boolean;
  recording: boolean;
  modelsLoaded: boolean;
  uptimeSec: number;
}

const POLL_INTERVAL = 3000;

export function useServer() {
  const [state, setState] = useState<ServerState>({
    online: false,
    recording: false,
    modelsLoaded: false,
    uptimeSec: 0,
  });

  useEffect(() => {
    let active = true;

    async function poll() {
      try {
        const health = await getHealth();
        if (active) {
          setState({
            online: true,
            recording: health.recording,
            modelsLoaded: health.models_loaded,
            uptimeSec: health.uptime_sec,
          });
        }
      } catch {
        if (active) {
          setState((prev) => ({ ...prev, online: false }));
        }
      }
    }

    poll();
    const id = setInterval(poll, POLL_INTERVAL);
    return () => {
      active = false;
      clearInterval(id);
    };
  }, []);

  return state;
}
