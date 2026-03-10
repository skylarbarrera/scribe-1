interface InnerPanelProps {
  variant?: "default" | "callout";
  children: React.ReactNode;
  className?: string;
}

export function InnerPanel({
  variant = "default",
  children,
  className = "",
}: InnerPanelProps) {
  const base = "rounded-panel";
  const variantClass =
    variant === "callout"
      ? "bg-accent-muted border border-border-accent"
      : "bg-surface-panel";

  return <div className={`${base} ${variantClass} ${className}`}>{children}</div>;
}
