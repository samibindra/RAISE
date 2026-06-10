import Image from "next/image"

import { cn } from "@/lib/utils"

type RaiseLogoMarkProps = {
  size?: number
  /** `embedded` = glassy tile on teal hero; `solid` = light card (toolbar, light UI). */
  variant?: "solid" | "embedded"
  className?: string
  imageClassName?: string
  priority?: boolean
  title?: string
}

/** Product mark: `public/logos/raise-mark.png` (SPA / stats + AI acceleration theme). */
export function RaiseLogoMark({
  size = 36,
  variant = "solid",
  className,
  imageClassName,
  priority,
  title = "RAISE",
}: RaiseLogoMarkProps) {
  return (
    <div
      className={cn(
        "shrink-0 overflow-hidden",
        variant === "embedded"
          ? "rounded-2xl border border-white/15 bg-gradient-to-br from-[#10384F]/75 via-[#0d2f42]/55 to-[#082030]/65 p-1 shadow-[inset_0_1px_0_0_rgba(255,255,255,0.14)] ring-1 ring-black/20 backdrop-blur-md"
          : "rounded-lg bg-white/95 p-0.5 shadow-sm ring-1 ring-black/5 dark:bg-white/10 dark:ring-white/10",
        className,
      )}
      title={title}
    >
      <Image
        src="/logos/raise-mark.png"
        alt="RAISE logo"
        width={size}
        height={size}
        className={cn(
          "rounded-md",
          variant === "embedded" && "opacity-[0.97] contrast-[1.02]",
          imageClassName,
        )}
        priority={priority}
      />
    </div>
  )
}
