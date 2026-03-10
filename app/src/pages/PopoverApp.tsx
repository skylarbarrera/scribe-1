import { useState } from "react";
import { SegmentedControl } from "../components/atoms";
import { MeetingsTab } from "../components/MeetingsTab";
import { VoicesTab } from "../components/VoicesTab";
import { AccountTab } from "../components/AccountTab";

type Tab = "meetings" | "voices" | "account";

const TABS: { value: Tab; label: string }[] = [
  { value: "meetings", label: "Meetings" },
  { value: "voices", label: "Voices" },
  { value: "account", label: "Account" },
];

export function PopoverApp() {
  const [tab, setTab] = useState<Tab>("meetings");

  return (
    <div className="flex h-screen w-screen flex-col overflow-hidden bg-surface-popover">
      {/* Header — pt-8 leaves room for macOS stoplight buttons */}
      <div className="shrink-0 px-3 pt-8 pb-2" data-tauri-drag-region>
        <SegmentedControl tabs={TABS} active={tab} onChange={setTab} />
      </div>

      {/* Scrollable content */}
      <div className="flex-1 overflow-y-auto px-3 pb-3 scrollbar-hide">
        <div className="transition-opacity duration-150 ease-out" key={tab}>
          {tab === "meetings" && <MeetingsTab />}
          {tab === "voices" && <VoicesTab />}
          {tab === "account" && <AccountTab />}
        </div>
      </div>
    </div>
  );
}
