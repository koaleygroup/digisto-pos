import { CheckIcon, CopyIcon } from "lucide-react"

import { useCopy } from "@/lib/copy"
import { appImageUrl } from "@/lib/site"
import { cn } from "@/lib/utils"

export function InstallCommand({ className, version = __APP_VERSION__ }: { className?: string; version?: string }) {
  const url = appImageUrl(version)
  const command = `curl -LO "${url}" && chmod +x Digisto-POS-${version}-x86_64.AppImage`
  const [copied, copy] = useCopy()
  return (
    <button
      type="button"
      aria-label={`Copy "${command}"`}
      onClick={() => void copy(command)}
      className={cn(
        "group inline-flex h-11 max-w-full items-center gap-3 rounded-sm border bg-card pr-3 pl-4 font-mono text-[13.5px] transition-colors hover:border-foreground/25",
        className
      )}
    >
      <span className="text-brand-ink select-none">$</span>
      <span className="min-w-0 truncate">{command}</span>
      <span className="ml-auto shrink-0 pl-2 text-muted-foreground transition-colors group-hover:text-foreground">
        {copied ? <CheckIcon className="size-4" /> : <CopyIcon className="size-4" />}
      </span>
    </button>
  )
}