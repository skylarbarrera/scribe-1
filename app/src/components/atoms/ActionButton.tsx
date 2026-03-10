interface ActionButtonProps {
  variant?: "default" | "primary" | "destructive";
  size?: "sm" | "full";
  children: React.ReactNode;
  onClick?: () => void;
  disabled?: boolean;
  type?: "button" | "submit";
}

export function ActionButton({
  variant = "default",
  size = "sm",
  children,
  onClick,
  disabled = false,
  type = "button",
}: ActionButtonProps) {
  const base =
    "inline-flex items-center justify-center rounded-button font-medium transition-all active:scale-[0.97] disabled:opacity-40 disabled:pointer-events-none";

  const sizeClass =
    size === "full"
      ? "h-[var(--size-button-full)] w-full text-[13px] px-4"
      : "h-[var(--size-button-sm)] text-[12px] px-3";

  const variantClass = {
    default: "bg-surface-panel text-text-primary hover:bg-surface-hover",
    primary: "bg-accent text-white hover:bg-accent-hover",
    destructive:
      "bg-surface-panel text-destructive hover:bg-surface-hover",
  }[variant];

  return (
    <button
      type={type}
      onClick={onClick}
      disabled={disabled}
      className={`${base} ${sizeClass} ${variantClass}`}
    >
      {children}
    </button>
  );
}
