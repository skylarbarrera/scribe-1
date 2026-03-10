import { useEffect, useState } from "react";
import { open } from "@tauri-apps/plugin-dialog";
import { useGoogleAuth } from "../hooks/use-google-auth";
import { useGoogleProfile } from "../hooks/use-google-profile";
import { useVoiceEnrollment } from "../hooks/use-voice-enrollment";
import {
  ActionButton,
  Avatar,
  InnerPanel,
  ListItem,
  SectionTitle,
  StatBox,
  StatusBadge,
} from "./atoms";

const STORAGE_KEY = "scribe:save-location";
const DEFAULT_PATH = "~/Documents/Scribe";

export function AccountTab() {
  const { status, email, enrolled, error, connect, disconnect, setEnrolled } =
    useGoogleAuth();
  const profile = useGoogleProfile(email);
  const enrollment = useVoiceEnrollment();
  const [savePath, setSavePath] = useState(
    () => localStorage.getItem(STORAGE_KEY) || DEFAULT_PATH
  );

  useEffect(() => {
    localStorage.setItem(STORAGE_KEY, savePath);
  }, [savePath]);

  const handleBrowse = async () => {
    try {
      const selected = await open({
        directory: true,
        title: "Choose meetings save location",
      });
      if (selected) {
        setSavePath(selected);
      }
    } catch {
      // User cancelled or dialog unavailable
    }
  };

  const displayName = profile?.name || (email ? email.split("@")[0] : null);
  const formattedName = displayName
    ? displayName.charAt(0).toUpperCase() + displayName.slice(1)
    : null;

  if (status !== "connected") {
    return (
      <div className="flex flex-col items-center justify-center gap-4 py-12">
        <div className="rounded-panel bg-surface-panel p-6 text-center space-y-3">
          <div className="text-[15px] font-medium text-text-primary">
            Connect Google Calendar
          </div>
          <p className="text-[12px] text-text-secondary max-w-[240px]">
            Automatically label meeting participants and sync your schedule.
          </p>
          {error && <p className="text-[12px] text-destructive">{error}</p>}
          <ActionButton
            variant="primary"
            size="full"
            disabled={status === "connecting"}
            onClick={connect}
          >
            {status === "connecting"
              ? "Waiting for authorization..."
              : "Connect Google Calendar"}
          </ActionButton>
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-4">
      {/* Profile header */}
      <div className="flex flex-col items-center gap-2 py-4">
        <Avatar
          name={formattedName ?? "U"}
          src={profile?.picture}
          size="lg"
        />
        <div className="text-center">
          <div className="text-[15px] font-semibold text-text-primary">
            {formattedName}
          </div>
          <div className="text-[12px] text-text-secondary">{email}</div>
        </div>
        <StatusBadge label="Connected" variant="green" />
      </div>

      {/* Stats */}
      <InnerPanel className="p-3">
        <div className="grid grid-cols-2 gap-2">
          <StatBox value={enrollment.speakers.length} label="Voices" />
          <StatBox value="12" label="Meetings" />
        </div>
      </InnerPanel>

      {/* Voice enrollment prompt */}
      {!enrolled && (
        <div className="space-y-2">
          <SectionTitle>Your Voice</SectionTitle>
          <InnerPanel variant="callout" className="p-3 space-y-2">
            <p className="text-[12px] text-text-secondary">
              Record a short clip so Scribe can recognize you in meetings.
            </p>

            {enrollment.state === "idle" && (
              <ActionButton
                variant="primary"
                size="full"
                onClick={() => {
                  if (formattedName)
                    enrollment.startRecording(formattedName);
                }}
              >
                Register Your Voice
              </ActionButton>
            )}

            {enrollment.state === "recording" && (
              <div className="space-y-2">
                <div className="flex items-center justify-between rounded-item bg-surface-elevated px-3 py-2">
                  <div className="flex items-center gap-2">
                    <span className="h-2 w-2 animate-pulse rounded-full bg-status-red" />
                    <span className="text-[12px] text-text-primary">
                      Recording... {enrollment.elapsed}s
                    </span>
                  </div>
                </div>
                <ActionButton
                  variant="destructive"
                  size="full"
                  onClick={() => {
                    enrollment.stopRecording();
                    setEnrolled(true);
                  }}
                >
                  Stop Recording
                </ActionButton>
              </div>
            )}

            {enrollment.state === "enrolling" && (
              <div className="rounded-item bg-surface-elevated px-3 py-2 text-center">
                <span className="text-[12px] text-text-secondary">
                  Processing...
                </span>
              </div>
            )}

            {enrollment.error && (
              <p className="text-[12px] text-destructive">
                {enrollment.error}
              </p>
            )}
          </InnerPanel>
        </div>
      )}

      {/* Storage location */}
      <div className="space-y-2">
        <SectionTitle>Storage</SectionTitle>
        <InnerPanel className="p-3 space-y-2">
          <div className="flex items-center justify-between">
            <div className="min-w-0 flex-1">
              <div className="text-[13px] text-text-primary">
                Save Location
              </div>
              <div className="truncate text-[11px] text-text-tertiary">
                {savePath}
              </div>
            </div>
            <ActionButton size="sm" onClick={handleBrowse}>
              Change
            </ActionButton>
          </div>
        </InnerPanel>
      </div>

      {/* Sync settings */}
      <div className="space-y-2">
        <SectionTitle>Sync</SectionTitle>
        <InnerPanel className="overflow-hidden">
          <ListItem
            title="Google Calendar"
            subtitle={email ?? undefined}
            trailing={
              <ActionButton size="sm" onClick={disconnect}>
                Disconnect
              </ActionButton>
            }
          />
        </InnerPanel>
      </div>

      {/* Sign out */}
      <ActionButton variant="destructive" size="full" onClick={disconnect}>
        Sign Out
      </ActionButton>
    </div>
  );
}
