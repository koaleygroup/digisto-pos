import type * as React from "react"

import { cn } from "@/lib/utils"

export function Wordmark({ className, ...props }: React.ComponentProps<"span">) {
  return (
    <span className={cn("inline-flex items-center gap-2 font-semibold tracking-tight", className)} {...props}>
      <img src="/images/logo.png" alt="" width={28} height={28} className="size-7" />
      Digisto
    </span>
  )
}