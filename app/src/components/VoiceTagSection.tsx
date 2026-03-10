import { useCallback, useEffect, useRef, useState } from "react";
import { deleteSpeaker, enrollSpeaker, getSpeakers } from "../lib/api";
import type { Speaker } from "../lib/types";

type EnrollState = "idle" | "recording" | "enrolling";

export function VoiceTagSection() {
  const [speakers, setSpeakers] = useState<Speaker[]>([]);
  const [name, setName] = useState("");
  const [state, setState] = useState<EnrollState>("idle");
  const [elapsed, setElapsed] = useState(0);
  const [error, setError] = useState<string | null>(null);

  const recorderRef = useRef<MediaRecorder | null>(null);
  const chunksRef = useRef<Blob[]>([]);
  const timerRef = useRef<ReturnType<typeof setInterval> | null>(null);
  const streamRef = useRef<MediaStream | null>(null);

  const fetchSpeakers = useCallback(async () => {
    try {
      const res = await getSpeakers();
      setSpeakers(res.speakers);
    } catch {
      /* ignore fetch errors on mount */
    }
  }, []);

  useEffect(() => {
    fetchSpeakers();
  }, [fetchSpeakers]);

  // Cleanup on unmount
  useEffect(() => {
    return () => {
      if (timerRef.current) clearInterval(timerRef.current);
      streamRef.current?.getTracks().forEach((t) => t.stop());
    };
  }, []);

  const stopRecording = useCallback(() => {
    recorderRef.current?.stop();
    if (timerRef.current) {
      clearInterval(timerRef.current);
      timerRef.current = null;
    }
  }, []);

  const startRecording = useCallback(async () => {
    setError(null);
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

        const blob = new Blob(chunksRef.current, {
          type: mimeType ?? "audio/webm",
        });
        setState("enrolling");
        try {
          await enrollSpeaker(name.trim(), blob);
          setName("");
          await fetchSpeakers();
        } catch (err) {
          setError(err instanceof Error ? err.message : "Enrollment failed");
        } finally {
          setState("idle");
          setElapsed(0);
        }
      };

      recorder.start();
      setState("recording");
      setElapsed(0);

      const start = Date.now();
      timerRef.current = setInterval(() => {
        const secs = Math.floor((Date.now() - start) / 1000);
        setElapsed(secs);
        if (secs >= 30) stopRecording();
      }, 1000);
    } catch (err) {
      setError(
        err instanceof Error ? err.message : "Could not access microphone"
      );
    }
  }, [name, fetchSpeakers, stopRecording]);

  const handleDelete = useCallback(
    async (speakerName: string) => {
      setError(null);
      try {
        await deleteSpeaker(speakerName);
        await fetchSpeakers();
      } catch (err) {
        setError(err instanceof Error ? err.message : "Delete failed");
      }
    },
    [fetchSpeakers]
  );

  return (
    <div className="space-y-3">
      <p className="text-sm text-gray-500">
        Voice enrollment lets Scribe recognize who is speaking.
      </p>

      {/* Enrolled speakers list */}
      {speakers.length > 0 && (
        <ul className="space-y-1">
          {speakers.map((s) => (
            <li
              key={s.name}
              className="flex items-center justify-between rounded-lg border border-gray-200 px-3 py-2"
            >
              <span className="text-sm font-medium text-gray-700">
                {s.name}
              </span>
              <button
                type="button"
                onClick={() => handleDelete(s.name)}
                className="text-xs text-red-500 hover:text-red-700"
              >
                Remove
              </button>
            </li>
          ))}
        </ul>
      )}

      {speakers.length === 0 && state === "idle" && (
        <div className="rounded-lg border border-dashed border-gray-300 p-6 text-center">
          <p className="text-sm text-gray-400">No voices enrolled yet.</p>
        </div>
      )}

      {/* Enroll form */}
      <div className="space-y-2">
        <input
          type="text"
          placeholder="Speaker name"
          value={name}
          onChange={(e) => setName(e.target.value)}
          disabled={state !== "idle"}
          className="w-full rounded-lg border border-gray-300 px-3 py-2 text-sm focus:border-blue-500 focus:outline-none disabled:opacity-50"
        />

        {state === "idle" && (
          <button
            type="button"
            onClick={startRecording}
            disabled={!name.trim()}
            className="w-full rounded-lg bg-blue-600 px-4 py-2 text-sm font-medium text-white hover:bg-blue-700 disabled:opacity-50"
          >
            Record Voice Sample
          </button>
        )}

        {state === "recording" && (
          <div className="space-y-2">
            <div className="flex items-center justify-between rounded-lg border border-red-200 bg-red-50 px-3 py-2">
              <div className="flex items-center gap-2">
                <span className="h-2 w-2 animate-pulse rounded-full bg-red-500" />
                <span className="text-sm text-red-700">Recording...</span>
              </div>
              <span className="text-xs text-red-500">{elapsed}s / 30s</span>
            </div>
            <button
              type="button"
              onClick={stopRecording}
              className="w-full rounded-lg bg-red-600 px-4 py-2 text-sm font-medium text-white hover:bg-red-700"
            >
              Stop &amp; Enroll
            </button>
          </div>
        )}

        {state === "enrolling" && (
          <div className="rounded-lg border border-blue-200 bg-blue-50 px-3 py-2 text-center">
            <span className="text-sm text-blue-700">
              Processing voice sample...
            </span>
          </div>
        )}
      </div>

      {/* Error display */}
      {error && (
        <p className="text-sm text-red-600">{error}</p>
      )}
    </div>
  );
}
