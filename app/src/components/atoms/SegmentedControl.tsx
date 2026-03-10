interface SegmentedControlProps<T extends string> {
  tabs: { value: T; label: string }[];
  active: T;
  onChange: (value: T) => void;
}

export function SegmentedControl<T extends string>({
  tabs,
  active,
  onChange,
}: SegmentedControlProps<T>) {
  const activeIndex = tabs.findIndex((t) => t.value === active);
  const widthPercent = 100 / tabs.length;

  return (
    <div className="relative flex h-[var(--size-control-height)] rounded-control bg-surface-panel p-[3px]">
      {/* Animated indicator */}
      <div
        className="absolute top-[3px] bottom-[3px] rounded-[6px] bg-[rgba(255,255,255,0.18)] shadow-control-indicator transition-transform duration-200 ease-out"
        style={{
          width: `calc(${widthPercent}% - 3px)`,
          transform: `translateX(calc(${activeIndex * 100}% + ${activeIndex * 3}px))`,
        }}
      />

      {tabs.map((tab) => (
        <button
          key={tab.value}
          onClick={() => onChange(tab.value)}
          className={`relative z-10 flex-1 text-[12px] font-medium transition-colors duration-150 ${
            tab.value === active ? "text-text-primary" : "text-text-secondary"
          }`}
        >
          {tab.label}
        </button>
      ))}
    </div>
  );
}
