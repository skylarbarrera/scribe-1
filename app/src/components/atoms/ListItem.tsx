interface ListItemProps {
  leading?: React.ReactNode;
  title: React.ReactNode;
  subtitle?: React.ReactNode;
  trailing?: React.ReactNode;
  onClick?: () => void;
}

export function ListItem({
  leading,
  title,
  subtitle,
  trailing,
  onClick,
}: ListItemProps) {
  return (
    <div
      className="flex cursor-default items-center gap-2.5 px-3 py-2 transition-colors hover:bg-surface-hover"
      onClick={onClick}
      role={onClick ? "button" : undefined}
    >
      {leading}
      <div className="min-w-0 flex-1">
        <div className="truncate text-[13px] text-text-primary">{title}</div>
        {subtitle && (
          <div className="truncate text-[11px] text-text-secondary">
            {subtitle}
          </div>
        )}
      </div>
      {trailing}
    </div>
  );
}
