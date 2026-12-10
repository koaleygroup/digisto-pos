import { Link, createFileRoute } from "@tanstack/react-router"
import { ChevronRightIcon, RssIcon } from "lucide-react"
import * as React from "react"

import { PostCover } from "@/components/blog/post-cover"
import { formatDate, getPosts, type PostSummary } from "@/lib/blog"
import { cn } from "@/lib/utils"

const title = "Blog · Digisto"
const description = "Product updates and release notes for Digisto."

export const Route = createFileRoute("/blog/")({
  loader: () => getPosts(),
  head: () => ({
    meta: [
      { title },
      { name: "description", content: description },
      { property: "og:title", content: title },
      { property: "og:description", content: description },
    ],
    links: [{ rel: "alternate", type: "application/rss+xml", title: "Digisto blog", href: "/blog/rss.xml" }],
  }),
  component: Blog,
})

const gutter = "px-4 sm:px-10"

function Blog() {
  const posts = Route.useLoaderData()
  const categories = [...new Set(posts.map((p) => p.category))].sort()
  const [category, setCategory] = React.useState<string>()
  const shown = category ? posts.filter((p) => p.category === category) : posts
  const featured = shown.slice(0, 3)

  return (
    <main className="flex-1">
      <section className={cn(gutter, "pt-20 pb-12 sm:pt-28 lg:pt-32")}>
        <h1 className="text-[44px] leading-none font-medium tracking-[-0.035em] sm:text-[60px]">Digisto blog</h1>
        <p className="mt-6 max-w-md text-[15px] leading-6 text-pretty text-muted-foreground">{description}</p>
      </section>

      <div className={cn(gutter, "flex items-end gap-6 border-b text-sm")}>
        <nav aria-label="Categories" className="-mb-px flex gap-6 overflow-x-auto">
          {[undefined, ...categories].map((c) => (
            <button
              key={c ?? ""}
              type="button"
              aria-pressed={category === c}
              onClick={() => setCategory(c)}
              className="shrink-0 border-b-2 border-transparent pb-3 whitespace-nowrap text-muted-foreground transition-colors hover:text-foreground aria-pressed:border-brand aria-pressed:text-foreground"
            >
              {c ?? "All posts"}
            </button>
          ))}
        </nav>
        <a href="/blog/rss.xml" className="ml-auto flex shrink-0 items-center gap-1.5 pb-3 text-muted-foreground transition-colors hover:text-foreground">
          <RssIcon className="size-3.5" /> RSS
        </a>
      </div>

      {featured.length > 0 ? (
        <>
          <section aria-label="Featured posts" className={cn("grid border-b", featured.length > 1 && "md:grid-cols-3")}>
            {featured.map((post, i) => (
              <FeaturedPost key={post.slug} post={post} index={i} wide={featured.length === 1} />
            ))}
          </section>
          {shown.length > featured.length && (
            <ol>
              {shown.map((post) => (
                <PostRow key={post.slug} post={post} />
              ))}
            </ol>
          )}
        </>
      ) : (
        <p className={cn(gutter, "py-16 text-muted-foreground")}>No posts yet.</p>
      )}
    </main>
  )
}

function FeaturedPost({ post, index, wide }: { post: PostSummary; index: number; wide: boolean }) {
  return (
    <article
      className={cn(
        "group relative flex flex-col",
        wide ? "md:grid md:grid-cols-[minmax(0,1.25fr)_minmax(0,1fr)]" : "border-b last:border-b-0 md:border-r md:border-b-0 md:last:border-r-0"
      )}
    >
      <PostCover mark={post.cover ?? post.category} tone={index === 1 ? "accent" : "ink"} large={wide} />
      <div className={cn(gutter, "flex flex-1 flex-col pt-6 pb-8", wide ? "md:justify-center md:border-l md:px-10 md:py-10 lg:px-12" : "md:px-6 lg:px-10")}>
        <h2 className={cn("font-medium tracking-[-0.015em]", wide ? "text-[17px] md:text-[24px] md:leading-tight" : "text-[17px]")}>
          <Link to="/blog/$slug" params={{ slug: post.slug }} className="after:absolute after:inset-0">
            {post.title}
          </Link>
        </h2>
        <p className={cn("mt-2 text-sm leading-6 text-muted-foreground", wide ? "md:mt-3 md:text-[15px]" : "line-clamp-2")}>{post.description}</p>
        <p className="mt-4 text-[13px] text-muted-foreground">
          {post.author.name} · <time dateTime={post.date}>{formatDate(post.date)}</time>
        </p>
        <span className={cn("flex items-center gap-1 pt-8 text-[13px] font-medium transition-colors group-hover:text-brand-ink", !wide && "mt-auto")}>
          Read the post <ChevronRightIcon className="size-3.5 transition-transform group-hover:translate-x-0.5" />
        </span>
      </div>
    </article>
  )
}

function PostRow({ post }: { post: PostSummary }) {
  return (
    <li className="border-b">
      <Link
        to="/blog/$slug"
        params={{ slug: post.slug }}
        className={cn(
          gutter,
          "group grid grid-cols-[1fr_auto] items-baseline gap-x-6 gap-y-1 py-4 text-sm transition-colors hover:bg-muted/50 sm:grid-cols-[8.5rem_minmax(0,1fr)_8rem_4.5rem_1rem]"
        )}
      >
        <time dateTime={post.date} className="col-span-2 text-[13px] text-muted-foreground tabular-nums sm:col-span-1">
          {formatDate(post.date)}
        </time>
        <span className="font-medium text-foreground">{post.title}</span>
        <span className="hidden text-[13px] text-muted-foreground sm:block">{post.category}</span>
        <span className="text-right text-[13px] text-muted-foreground tabular-nums sm:text-left">{post.minutes} min</span>
        <ChevronRightIcon className="hidden size-3.5 self-center text-muted-foreground transition-transform group-hover:translate-x-0.5 group-hover:text-foreground sm:block" />
      </Link>
    </li>
  )
}