import { useState } from "react";
import { useServer } from "../hooks/use-server";
import { AuthSection } from "../components/AuthSection";
import { SpeakerReviewSection } from "../components/SpeakerReviewSection";
import { VoiceTagSection } from "../components/VoiceTagSection";

type Tab = "auth" | "settings" | "voices" | "review";

export function SettingsPage() {
  const [tab, setTab] = useState<Tab>("auth");
  const server = useServer();

  return (
    <div className="flex h-screen flex-col bg-white">
      {/* Status bar */}
      <div className="flex items-center gap-2 border-b px-4 py-2">
        <span
          className={`inline-block h-2 w-2 rounded-full ${server.online ? "bg-green-500" : "bg-red-500"}`}
        />
        <span className="text-xs text-gray-500">
          {server.online
            ? `Server online${server.recording ? " · Recording" : ""}`
            : "Server offline"}
        </span>
      </div>

      {/* Tabs */}
      <div className="flex border-b">
        {(
          [
            ["auth", "Account"],
            ["settings", "Settings"],
            ["voices", "Voices"],
            ["review", "Review"],
          ] as const
        ).map(([key, label]) => (
          <button
            key={key}
            onClick={() => setTab(key)}
            className={`px-4 py-2 text-sm font-medium ${
              tab === key
                ? "border-b-2 border-blue-600 text-blue-600"
                : "text-gray-500 hover:text-gray-700"
            }`}
          >
            {label}
          </button>
        ))}
      </div>

      {/* Content */}
      <div className="flex-1 overflow-y-auto p-4">
        {tab === "auth" && <AuthSection />}
        {tab === "settings" && (
          <div className="space-y-4">
            <h2 className="text-lg font-semibold">Settings</h2>
            <p className="text-sm text-gray-500">
              Settings will appear here once available.
            </p>
          </div>
        )}
        {tab === "voices" && <VoiceTagSection />}
        {tab === "review" && <SpeakerReviewSection />}
      </div>
    </div>
  );
}
