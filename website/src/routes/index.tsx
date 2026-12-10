import { Link, createFileRoute } from "@tanstack/react-router"
import { ArrowRightIcon, DownloadIcon } from "lucide-react"

import { InstallCommand } from "@/components/install-command"
import { appImageUrl, isPrerelease, site } from "@/lib/site"

export const Route = createFileRoute("/")({
  component: Home,
})

const features = [
  {
    title: "Till",
    text: "Ring up a sale, take the payments you have switched on, and print a receipt.",
    slug: "till",
  },
  {
    title: "Stock",
    text: "Keep products, receive goods, look up suppliers, and export a price list for the shelf.",
    slug: "stock",
  },
  {
    title: "Books",
    text: "Review sales for today, this week, this month, or a range you choose.",
    slug: "books",
  },
  {
    title: "Clients",
    text: "Keep credit customers and record the payments they make against what they owe.",
    slug: "clients",
  },
  {
    title: "Staff",
    text: "Tellers, managers, and stock managers each sign in with their own account.",
    slug: "staff",
  },
  {
    title: "Settings",
    text: "Appearance, receipts, payments, printers and devices, mail, and your password.",
    slug: "settings",
  },
]

function Home() {
  const version = __APP_VERSION__
  const prerelease = isPrerelease(version)

  return (
    <main>
      {/* Hero: brand first, one headline, one sentence, CTA, full-bleed product image */}
      <section
        aria-labelledby="hero-brand"
        className="relative isolate min-h-[calc(100svh-3.5rem)] overflow-hidden border-b"
      >
        <div className="absolute inset-0 -z-10">
          <img
            src="/images/dashboard.png"
            alt=""
            className="size-full object-cover object-top opacity-[0.18] dark:opacity-[0.28]"
          />
          <div className="absolute inset-0 bg-gradient-to-b from-background via-background/85 to-background" />
        </div>

        <div className="mx-auto flex min-h-[calc(100svh-3.5rem)] max-w-6xl flex-col justify-center px-4 py-16 sm:px-10 sm:py-20">
          <p
            id="hero-brand"
            className="animate-in fade-in slide-in-from-bottom-2 text-[clamp(2.75rem,8vw,5.5rem)] leading-[0.95] font-semibold tracking-[-0.04em] text-foreground duration-700"
          >
            Digisto
          </p>
          <h1 className="animate-in fade-in slide-in-from-bottom-3 mt-5 max-w-2xl text-[clamp(1.35rem,3.2vw,2rem)] leading-[1.25] font-medium tracking-[-0.02em] text-pretty duration-700 delay-100 fill-mode-both">
            {site.tagline}
          </h1>
          <p className="animate-in fade-in slide-in-from-bottom-3 mt-4 max-w-xl text-[17px] leading-[1.55] text-pretty text-muted-foreground duration-700 delay-200 fill-mode-both">
            A native Qt till for shops—sales, stock, and credit stay on the machine you run it on.
          </p>
          <div className="animate-in fade-in slide-in-from-bottom-3 mt-10 flex flex-col gap-3 sm:flex-row sm:flex-wrap sm:items-center duration-700 delay-300 fill-mode-both">
            <a
              href={appImageUrl(version)}
              className="group inline-flex h-11 items-center justify-center gap-2 rounded-sm bg-primary px-5 text-sm font-medium tracking-[-0.01em] text-primary-foreground transition-colors hover:bg-primary/85 max-sm:w-full"
            >
              <DownloadIcon className="size-4" />
              Download v{version}
              {prerelease ? " (pre-release)" : ""}
            </a>
            <Link
              to="/docs/$"
              params={{ _splat: "getting-started" }}
              className="group inline-flex h-11 items-center justify-center gap-2 rounded-sm border bg-card/80 px-5 text-sm font-medium backdrop-blur transition-colors hover:border-foreground/25 max-sm:w-full"
            >
              Get started
              <ArrowRightIcon className="size-4 transition-transform group-hover:translate-x-0.5" />
            </Link>
          </div>
        </div>
      </section>

      <section aria-label="Product preview" className="border-b px-4 py-12 sm:px-10 sm:py-16">
        <div className="mx-auto max-w-6xl overflow-hidden rounded-md border bg-card shadow-[0_24px_80px_-40px_rgba(0,0,0,0.35)] transition-transform duration-500 hover:-translate-y-0.5">
          <img
            src="/images/dashboard.png"
            alt="Digisto dashboard showing sales and inventory summary"
            width={3200}
            height={1904}
            className="w-full"
          />
        </div>
      </section>

      <section id="features" aria-labelledby="features-title" className="border-b px-4 py-16 sm:px-10 sm:py-20">
        <div className="mx-auto max-w-6xl">
          <h2
            id="features-title"
            className="max-w-2xl text-[28px] leading-[1.2] font-medium tracking-[-0.03em] text-pretty sm:text-[32px]"
          >
            What you can do.{" "}
            <span className="text-muted-foreground">The same parts of Digisto you use at the counter.</span>
          </h2>
          <ul className="mt-12 grid gap-x-10 gap-y-10 sm:grid-cols-2 lg:grid-cols-3">
            {features.map((f) => (
              <li key={f.slug} className="border-t pt-5">
                <Link
                  to="/docs/$"
                  params={{ _splat: f.slug }}
                  className="text-[17px] font-medium tracking-[-0.01em] underline decoration-transparent underline-offset-4 transition-colors hover:decoration-brand"
                >
                  {f.title}
                </Link>
                <p className="mt-2 text-sm leading-6 text-pretty text-muted-foreground">{f.text}</p>
              </li>
            ))}
          </ul>
        </div>
      </section>

      <section aria-labelledby="download-title" className="border-b px-4 py-16 sm:px-10 sm:py-20">
        <div className="mx-auto max-w-6xl">
          <h2 id="download-title" className="text-[28px] leading-[1.2] font-medium tracking-[-0.03em] sm:text-[32px]">
            Download for Linux
          </h2>
          <p className="mt-4 max-w-xl text-[17px] leading-[1.5] text-pretty text-muted-foreground">
            The latest x86_64 AppImage from GitHub Releases. Make it executable, then run it—no installer required.
          </p>
          <div className="mt-8 flex flex-col gap-4">
            <InstallCommand className="max-w-full sm:max-w-2xl" />
            <p className="text-sm text-muted-foreground">
              See the{" "}
              <Link
                to="/docs/$"
                params={{ _splat: "download" }}
                className="font-medium text-foreground underline-offset-2 hover:underline"
              >
                download guide
              </Link>{" "}
              for details and updates.
            </p>
          </div>
        </div>
      </section>

      <section aria-labelledby="cta-title" className="px-4 py-16 sm:px-10 sm:py-20 lg:pb-28">
        <div className="mx-auto max-w-6xl">
          <h2 id="cta-title" className="max-w-xl text-[28px] leading-[1.2] font-medium tracking-[-0.03em] sm:text-[32px]">
            Ready to try Digisto?
          </h2>
          <p className="mt-4 max-w-lg text-[17px] leading-[1.5] text-muted-foreground">
            Read getting started, create the owner account, and open the till on your Linux machine.
          </p>
          <span className="mt-8 flex flex-col gap-3 sm:flex-row sm:items-center">
            <Link
              to="/docs"
              className="group inline-flex h-11 items-center justify-center gap-2 rounded-sm bg-primary px-5 text-sm font-medium text-primary-foreground hover:bg-primary/85 max-sm:w-full"
            >
              Open the docs
              <ArrowRightIcon className="size-4 transition-transform group-hover:translate-x-0.5" />
            </Link>
            <a href={site.repo} className="text-sm font-medium text-muted-foreground hover:text-foreground">
              Star on GitHub
            </a>
          </span>
        </div>
      </section>
    </main>
  )
}
