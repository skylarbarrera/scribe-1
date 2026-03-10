import { useEffect, useRef, useState } from "react";

interface DropdownOption {
  value: string;
  label: string;
  subtitle?: string;
}

interface DropdownProps {
  options: DropdownOption[];
  value: string;
  onChange: (value: string) => void;
  placeholder?: string;
}

export function Dropdown({
  options,
  value,
  onChange,
  placeholder = "Select...",
}: DropdownProps) {
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);

  const selected = options.find((o) => o.value === value);

  useEffect(() => {
    function handleClick(e: MouseEvent) {
      if (ref.current && !ref.current.contains(e.target as Node)) {
        setOpen(false);
      }
    }
    if (open) {
      document.addEventListener("mousedown", handleClick);
      return () => document.removeEventListener("mousedown", handleClick);
    }
  }, [open]);

  return (
    <div ref={ref} className="relative">
      {/* Trigger */}
      <button
        type="button"
        onClick={() => setOpen(!open)}
        className="flex w-full items-center justify-between rounded-item bg-surface-elevated px-3 py-2 text-left transition-colors hover:bg-surface-hover"
      >
        <span
          className={`text-[13px] ${selected ? "text-text-primary" : "text-text-tertiary"}`}
        >
          {selected?.label ?? placeholder}
        </span>
        <svg
          width="12"
          height="12"
          viewBox="0 0 12 12"
          fill="none"
          className={`text-text-tertiary transition-transform ${open ? "rotate-180" : ""}`}
        >
          <path
            d="M3 4.5L6 7.5L9 4.5"
            stroke="currentColor"
            strokeWidth="1.5"
            strokeLinecap="round"
            strokeLinejoin="round"
          />
        </svg>
      </button>

      {/* Menu */}
      {open && (
        <div className="absolute left-0 right-0 top-full z-50 mt-1 overflow-hidden rounded-panel border border-border-default bg-[rgba(40,40,40,0.95)] shadow-popover backdrop-blur-xl">
          {options.map((opt) => (
            <button
              key={opt.value}
              type="button"
              onClick={() => {
                onChange(opt.value);
                setOpen(false);
              }}
              className={`flex w-full flex-col px-3 py-2 text-left transition-colors hover:bg-surface-hover ${
                opt.value === value ? "bg-surface-selected" : ""
              }`}
            >
              <span className="text-[13px] text-text-primary">
                {opt.label}
              </span>
              {opt.subtitle && (
                <span className="text-[11px] text-text-tertiary">
                  {opt.subtitle}
                </span>
              )}
            </button>
          ))}
          {options.length === 0 && (
            <div className="px-3 py-2 text-[12px] text-text-tertiary">
              No options available
            </div>
          )}
        </div>
      )}
    </div>
  );
}
