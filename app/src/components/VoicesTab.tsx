import { useCallback } from "react";
import { deleteSpeaker } from "../lib/api";
import { useVoiceEnrollment } from "../hooks/use-voice-enrollment";
import {
  ActionButton,
  Avatar,
  InnerPanel,
  ListItem,
  SectionTitle,
} from "./atoms";

export function VoicesTab() {
  const {
    speakers,
    name,
    setName,
    state,
    elapsed,
    error,
    startRecording,
    stopRecording,
    fetchSpeakers,
  } = useVoiceEnrollment();

  const handleDelete = useCallback(
    async (speakerName: string) => {
      try {
        await deleteSpeaker(speakerName);
        await fetchSpeakers();
      } catch {
        // handled silently
      }
    },
    [fetchSpeakers]
  );

  return (
    <div className="space-y-4">
      {/* Enrolled voices */}
      {speakers.length > 0 && (
        <div className="space-y-2">
          <SectionTitle>Recognized Voices</SectionTitle>
          <InnerPanel className="divide-y divide-border-subtle overflow-hidden">
            {speakers.map((s) => (
              <ListItem
                key={s.name}
                leading={<Avatar name={s.name} size="sm" />}
                title={s.name}
                subtitle={s.role ?? "Speaker"}
                trailing={
                  <ActionButton
                    size="sm"
                    variant="destructive"
                    onClick={() => handleDelete(s.name)}
                  >
                    Remove
                  </ActionButton>
                }
              />
            ))}
          </InnerPanel>
        </div>
      )}

      {/* Enrollment section */}
      <div className="space-y-2">
        <SectionTitle>Enroll New Voice</SectionTitle>
        <InnerPanel className="p-3 space-y-2.5">
          <input
            type="text"
            placeholder="Speaker name"
            value={name}
            onChange={(e) => setName(e.target.value)}
            disabled={state !== "idle"}
            className="w-full rounded-item bg-surface-elevated px-3 py-2 text-[13px] text-text-primary placeholder:text-text-tertiary outline-none disabled:opacity-50"
          />

          {state === "idle" && (
            <ActionButton
              variant="primary"
              size="full"
              disabled={!name.trim()}
              onClick={() => startRecording()}
            >
              Record Voice Sample
            </ActionButton>
          )}

          {state === "recording" && (
            <div className="space-y-2">
              <div className="flex items-center justify-between rounded-item bg-surface-elevated px-3 py-2">
                <div className="flex items-center gap-2">
                  <span className="h-2 w-2 animate-pulse rounded-full bg-status-red" />
                  <span className="text-[12px] text-text-primary">
                    Recording...
                  </span>
                </div>
                <span className="text-[11px] text-text-secondary">
                  {elapsed}s / 30s
                </span>
              </div>
              <ActionButton
                variant="destructive"
                size="full"
                onClick={stopRecording}
              >
                Stop & Enroll
              </ActionButton>
            </div>
          )}

          {state === "enrolling" && (
            <div className="rounded-item bg-surface-elevated px-3 py-2 text-center">
              <span className="text-[12px] text-text-secondary">
                Processing voice sample...
              </span>
            </div>
          )}

          {error && <p className="text-[12px] text-destructive">{error}</p>}
        </InnerPanel>
      </div>

      {speakers.length === 0 && state === "idle" && (
        <div className="rounded-panel border border-dashed border-border-default p-6 text-center">
          <p className="text-[12px] text-text-tertiary">
            No voices enrolled yet.
          </p>
        </div>
      )}
    </div>
  );
}
