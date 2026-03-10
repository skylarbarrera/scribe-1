import { useCallback, useEffect, useRef, useState } from "react";
import { openUrl } from "@tauri-apps/plugin-opener";
import {
  getCalendarAuthUrl,
  getCalendarStatus,
  disconnectCalendar,
  getSpeakers,
} from "../lib/api";

type Status = "disconnected" | "connecting" | "connected";

const POLL_INTERVAL_MS = 2_000;
const POLL_TIMEOUT_MS = 5 * 60 * 1_000;

export function useGoogleAuth() {
  const [status, setStatus] = useState<Status>("disconnected");
  const [email, setEmail] = useState<string | null>(null);
  const [enrolled, setEnrolled] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const pollRef = useRef<ReturnType<typeof setInterval> | null>(null);
  const timeoutRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  const stopPolling = useCallback(() => {
    if (pollRef.current) {
      clearInterval(pollRef.current);
      pollRef.current = null;
    }
    if (timeoutRef.current) {
      clearTimeout(timeoutRef.current);
      timeoutRef.current = null;
    }
  }, []);

  const checkEnrolled = useCallback(async (userEmail: string) => {
    try {
      const { speakers } = await getSpeakers();
      const nameFromEmail = userEmail.split("@")[0];
      const displayName =
        nameFromEmail.charAt(0).toUpperCase() + nameFromEmail.slice(1);
      if (
        speakers.some(
          (s) =>
            s.name === displayName ||
            s.name.toLowerCase() === nameFromEmail.toLowerCase()
        )
      ) {
        setEnrolled(true);
      }
    } catch {
      // can't check — show prompt anyway
    }
  }, []);

  useEffect(() => {
    getCalendarStatus()
      .then((res) => {
        if (res.connected) {
          setStatus("connected");
          setEmail(res.email);
          if (res.email) checkEnrolled(res.email);
        }
      })
      .catch(() => {});

    return stopPolling;
  }, [stopPolling, checkEnrolled]);

  const connect = useCallback(async () => {
    setError(null);
    setStatus("connecting");

    try {
      const { url } = await getCalendarAuthUrl();
      await openUrl(url);

      pollRef.current = setInterval(async () => {
        try {
          const res = await getCalendarStatus();
          if (res.connected) {
            setStatus("connected");
            setEmail(res.email);
            stopPolling();
            if (res.email) checkEnrolled(res.email);
          }
        } catch {}
      }, POLL_INTERVAL_MS);

      timeoutRef.current = setTimeout(() => {
        stopPolling();
        setStatus("disconnected");
        setError("Connection timed out. Please try again.");
      }, POLL_TIMEOUT_MS);
    } catch (err) {
      setStatus("disconnected");
      setError(
        err instanceof Error ? err.message : "Failed to start OAuth flow"
      );
    }
  }, [stopPolling, checkEnrolled]);

  const disconnect = useCallback(async () => {
    try {
      await disconnectCalendar();
    } catch {}
    setStatus("disconnected");
    setEmail(null);
    setEnrolled(false);
    setError(null);
  }, []);

  return { status, email, enrolled, error, connect, disconnect, setEnrolled };
}
