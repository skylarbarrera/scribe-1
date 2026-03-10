interface StatBoxProps {
  value: string | number;
  label: string;
}

export function StatBox({ value, label }: StatBoxProps) {
  return (
    <div className="flex flex-col items-center rounded-item bg-surface-elevated px-3 py-2.5">
      <span className="text-[18px] font-semibold text-text-primary">
        {value}
      </span>
      <span className="text-[11px] text-text-secondary">{label}</span>
    </div>
  );
}
