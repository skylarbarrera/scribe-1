import { useCallback, useEffect, useRef, useState } from "react";
import { openUrl } from "@tauri-apps/plugin-opener";
import {
  getCalendarAuthUrl,
  getCalendarStatus,
  disconnectCalendar,
  enrollSpeaker,
  getSpeakers,
} from "../lib/api";

type Status = "disconnected" | "connecting" | "connected";
type EnrollStep = "prompt" | "recording" | "enrolling" | "done";

const POLL_INTERVAL_MS = 2_000;
const POLL_TIMEOUT_MS = 5 * 60 * 1_000; // 5 minutes

export function AuthSection() {
  const [status, setStatus] = useState<Status>("disconnected");
  const [email, setEmail] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const pollRef = useRef<ReturnType<typeof setInterval> | null>(null);
  const timeoutRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  // Voice enrollment state
  const [enrollStep, setEnrollStep] = useState<EnrollStep>("prompt");
  const [enrollElapsed, setEnrollElapsed] = useState(0);
  const [enrollError, setEnrollError] = useState<string | null>(null);
  const recorderRef = useRef<MediaRecorder | null>(null);
  const chunksRef = useRef<Blob[]>([]);
  const enrollTimerRef = useRef<ReturnType<typeof setInterval> | null>(null);
  const streamRef = useRef<MediaStream | null>(null);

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

  // Check if the user's voice is already enrolled.
  const checkEnrolled = useCallback(async (userEmail: string) => {
    try {
      const { speakers } = await getSpeakers();
      const nameFromEmail = userEmail.split("@")[0];
      const displayName = nameFromEmail.charAt(0).toUpperCase() + nameFromEmail.slice(1);
      if (speakers.some((s) => s.name === displayName || s.name.toLowerCase() === nameFromEmail.toLowerCase())) {
        setEnrollStep("done");
      }
    } catch {
      // Can't check — show the prompt anyway.
    }
  }, []);

  // Check status on mount.
  useEffect(() => {
    getCalendarStatus()
      .then((res) => {
        if (res.connected) {
          setStatus("connected");
          setEmail(res.email);
          if (res.email) checkEnrolled(res.email);
        }
      })
      .catch(() => {
        // Server may be offline — stay disconnected.
      });

    return stopPolling;
  }, [stopPolling, checkEnrolled]);

  // Cleanup recording on unmount.
  useEffect(() => {
    return () => {
      if (enrollTimerRef.current) clearInterval(enrollTimerRef.current);
      streamRef.current?.getTracks().forEach((t) => t.stop());
    };
  }, []);

  const handleConnect = useCallback(async () => {
    setError(null);
    setStatus("connecting");

    try {
      const { url } = await getCalendarAuthUrl();
      await openUrl(url);

      // Poll for connection status.
      pollRef.current = setInterval(async () => {
        try {
          const res = await getCalendarStatus();
          if (res.connected) {
            setStatus("connected");
            setEmail(res.email);
            stopPolling();
            if (res.email) checkEnrolled(res.email);
          }
        } catch {
          // Ignore transient errors during polling.
        }
      }, POLL_INTERVAL_MS);

      // Stop polling after timeout.
      timeoutRef.current = setTimeout(() => {
        stopPolling();
        setStatus("disconnected");
        setError("Connection timed out. Please try again.");
      }, POLL_TIMEOUT_MS);
    } catch (err) {
      setStatus("disconnected");
      setError(err instanceof Error ? err.message : "Failed to start OAuth flow");
    }
  }, [stopPolling, checkEnrolled]);

  const stopEnrollRecording = useCallback(() => {
    recorderRef.current?.stop();
    if (enrollTimerRef.current) {
      clearInterval(enrollTimerRef.current);
      enrollTimerRef.current = null;
    }
  }, []);

  const startEnrollRecording = useCallback(async () => {
    if (!email) return;
    setEnrollError(null);

    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      streamRef.current = stream;

      const mimeType = MediaRecorder.isTypeSupported("audio/webm;codecs=opus")
        ? "audio/webm;codecs=opus"
        : undefined;
      const recorder = new MediaRecorder(stream, mimeType ? { mimeType } : {});
      recorderRef.current = recorder;
      chunksRef.current = [];

      recorder.ondataavailable = (e) => {
        if (e.data.size > 0) chunksRef.current.push(e.data);
      };

      recorder.onstop = async () => {
        stream.getTracks().forEach((t) => t.stop());
        streamRef.current = null;

        const blob = new Blob(chunksRef.current, { type: mimeType ?? "audio/webm" });
        const nameFromEmail = email.split("@")[0];
        const displayName = nameFromEmail.charAt(0).toUpperCase() + nameFromEmail.slice(1);

        setEnrollStep("enrolling");
        try {
          await enrollSpeaker(displayName, blob);
          setEnrollStep("done");
        } catch (err) {
          setEnrollError(err instanceof Error ? err.message : "Enrollment failed");
          setEnrollStep("prompt");
        }
        setEnrollElapsed(0);
      };

      recorder.start();
      setEnrollStep("recording");
      setEnrollElapsed(0);

      const start = Date.now();
      enrollTimerRef.current = setInterval(() => {
        const secs = Math.floor((Date.now() - start) / 1000);
        setEnrollElapsed(secs);
        if (secs >= 15) stopEnrollRecording();
      }, 1000);
    } catch (err) {
      setEnrollError(err instanceof Error ? err.message : "Could not access microphone");
    }
  }, [email, stopEnrollRecording]);

  const handleDisconnect = useCallback(async () => {
    try {
      await disconnectCalendar();
    } catch {
      // Disconnect locally even if revocation fails.
    }
    setStatus("disconnected");
    setEmail(null);
    setError(null);
  }, []);

  if (status === "connected") {
    return (
      <div className="space-y-4">
        <div className="flex items-center gap-2">
          <span className="inline-block h-2 w-2 rounded-full bg-green-500" />
          <span className="text-sm text-gray-700">
            Connected as <strong>{email}</strong>
          </span>
        </div>

        {/* Voice enrollment */}
        {enrollStep === "prompt" && (
          <div className="rounded-md border border-blue-200 bg-blue-50 p-4 space-y-2">
            <p className="text-sm font-medium text-blue-900">Register your voice</p>
            <p className="text-xs text-blue-700">
              Record a short clip so Scribe can recognize you in meetings.
            </p>
            {enrollError && <p className="text-xs text-red-600">{enrollError}</p>}
            <button
              onClick={startEnrollRecording}
              className="rounded bg-blue-600 px-3 py-1.5 text-sm font-medium text-white hover:bg-blue-700"
            >
              Start Recording
            </button>
          </div>
        )}

        {enrollStep === "recording" && (
          <div className="rounded-md border border-red-200 bg-red-50 p-4 space-y-2">
            <p className="text-sm font-medium text-red-900">
              Recording... {enrollElapsed}s
            </p>
            <p className="text-xs text-red-700">
              Speak naturally for 5-10 seconds, then stop.
            </p>
            <button
              onClick={stopEnrollRecording}
              disabled={enrollElapsed < 3}
              className="rounded bg-red-600 px-3 py-1.5 text-sm font-medium text-white hover:bg-red-700 disabled:opacity-50"
            >
              Stop Recording
            </button>
          </div>
        )}

        {enrollStep === "enrolling" && (
          <div className="rounded-md border border-gray-200 bg-gray-50 p-4">
            <p className="text-sm text-gray-600">Processing voice sample...</p>
          </div>
        )}

        {enrollStep === "done" && (
          <div className="rounded-md border border-green-200 bg-green-50 p-3">
            <p className="text-sm text-green-800">Your voice is registered.</p>
          </div>
        )}

        <button
          onClick={handleDisconnect}
          className="rounded bg-gray-200 px-3 py-1.5 text-sm text-gray-700 hover:bg-gray-300"
        >
          Disconnect
        </button>
      </div>
    );
  }

  return (
    <div className="space-y-3">
      <p className="text-sm text-gray-500">
        Connect your Google Calendar to automatically label meeting participants.
      </p>
      {error && <p className="text-sm text-red-600">{error}</p>}
      <button
        onClick={handleConnect}
        disabled={status === "connecting"}
        className="rounded bg-blue-600 px-4 py-2 text-sm font-medium text-white hover:bg-blue-700 disabled:opacity-50"
      >
        {status === "connecting" ? "Waiting for authorization..." : "Connect Google Calendar"}
      </button>
    </div>
  );
}
