import { useState } from "react";

const AVATAR_COLORS = [
  "var(--color-avatar-1)",
  "var(--color-avatar-2)",
  "var(--color-avatar-3)",
  "var(--color-avatar-4)",
  "var(--color-avatar-5)",
  "var(--color-avatar-6)",
];

function hashName(name: string): number {
  let hash = 0;
  for (let i = 0; i < name.length; i++) {
    hash = (hash * 31 + name.charCodeAt(i)) | 0;
  }
  return Math.abs(hash);
}

function getInitials(name: string): string {
  return name
    .split(/\s+/)
    .map((w) => w[0])
    .join("")
    .toUpperCase()
    .slice(0, 2);
}

interface AvatarProps {
  name: string;
  src?: string | null;
  size?: "sm" | "lg";
  className?: string;
}

export function Avatar({ name, src, size = "sm", className = "" }: AvatarProps) {
  const color = AVATAR_COLORS[hashName(name) % AVATAR_COLORS.length];
  const initials = getInitials(name);
  const isLg = size === "lg";
  const [imgError, setImgError] = useState(false);

  const sizeVal = isLg ? "var(--size-avatar-lg)" : "var(--size-avatar-sm)";

  if (src && !imgError) {
    return (
      <img
        src={src}
        alt={name}
        onError={() => setImgError(true)}
        className={`shrink-0 rounded-avatar object-cover ${className}`}
        style={{ width: sizeVal, height: sizeVal }}
        referrerPolicy="no-referrer"
      />
    );
  }

  return (
    <div
      className={`flex shrink-0 items-center justify-center rounded-avatar font-semibold text-white ${className}`}
      style={{
        backgroundColor: color,
        width: sizeVal,
        height: sizeVal,
        fontSize: isLg ? 22 : 11,
      }}
    >
      {initials}
    </div>
  );
}
