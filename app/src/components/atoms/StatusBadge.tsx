type BadgeVariant = "green" | "blue" | "orange" | "red";

interface StatusBadgeProps {
  label: string;
  variant?: BadgeVariant;
}

const dotColor: Record<BadgeVariant, string> = {
  green: "bg-status-green",
  blue: "bg-status-blue",
  orange: "bg-status-orange",
  red: "bg-status-red",
};

const textColor: Record<BadgeVariant, string> = {
  green: "text-status-green",
  blue: "text-status-blue",
  orange: "text-status-orange",
  red: "text-status-red",
};

export function StatusBadge({ label, variant = "green" }: StatusBadgeProps) {
  return (
    <span className="inline-flex items-center gap-1.5">
      <span className={`h-1.5 w-1.5 rounded-full ${dotColor[variant]}`} />
      <span className={`text-[11px] font-medium ${textColor[variant]}`}>
        {label}
      </span>
    </span>
  );
}
