interface SectionTitleProps {
  children: React.ReactNode;
}

export function SectionTitle({ children }: SectionTitleProps) {
  return (
    <h3 className="text-[11px] font-semibold uppercase tracking-[0.4px] text-text-tertiary">
      {children}
    </h3>
  );
}
