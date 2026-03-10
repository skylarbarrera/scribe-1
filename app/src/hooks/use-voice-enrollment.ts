import { useCallback, useEffect, useRef, useState } from "react";
import { enrollSpeaker, getSpeakers } from "../lib/api";
import type { Speaker } from "../lib/types";

type EnrollState = "idle" | "recording" | "enrolling";

export function useVoiceEnrollment() {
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
    } catch {}
  }, []);

  useEffect(() => {
    fetchSpeakers();
  }, [fetchSpeakers]);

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

  const startRecording = useCallback(
    async (speakerName?: string) => {
      const enrollName = speakerName ?? name.trim();
      if (!enrollName) return;
      setError(null);

      try {
        const stream = await navigator.mediaDevices.getUserMedia({
          audio: true,
        });
        streamRef.current = stream;

        const mimeType = MediaRecorder.isTypeSupported("audio/webm;codecs=opus")
          ? "audio/webm;codecs=opus"
          : undefined;
        const recorder = new MediaRecorder(
          stream,
          mimeType ? { mimeType } : {}
        );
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
            await enrollSpeaker(enrollName, blob);
            setName("");
            await fetchSpeakers();
          } catch (err) {
            setError(
              err instanceof Error ? err.message : "Enrollment failed"
            );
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
    },
    [name, fetchSpeakers, stopRecording]
  );

  return {
    speakers,
    name,
    setName,
    state,
    elapsed,
    error,
    startRecording,
    stopRecording,
    fetchSpeakers,
  };
}
