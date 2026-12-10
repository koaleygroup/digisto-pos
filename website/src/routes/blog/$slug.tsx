import { Link, createFileRoute } from "@tanstack/react-router"
import { ArrowLeftIcon, CheckIcon, LinkIcon } from "lucide-react"
import * as React from "react"

import { useActiveHeading } from "@/components/docs/toc"
import { DocContent } from "@/components/docs/doc-content"
import { XIcon } from "@/components/icons"
import { NotFound } from "@/components/not-found"
import { formatDate, getPost, type Post } from "@/lib/blog"
import { copiedFor, copyText } from "@/lib/copy"
import { site } from "@/lib/site"
import { cn } from "@/lib/utils"

export const Route = createFileRoute("/blog/$slug")({
  loader: ({ params }) => getPost({ data: { slug: params.slug } }),
  head: ({ loaderData: post }) => {
    if (!post) return {}
    const title = `${post.title} · Digisto`
    return {
      meta: [
        { title },
        { name: "description", content: post.description },
        { property: "og:type", content: "article" },
        { property: "og:title", content: title },
        { property: "og:description", content: post.description },
        { property: "article:published_time", content: post.date },
        { name: "author", content: post.author.name },
      ],
      links: [{ rel: "alternate", type: "application/rss+xml", title: "Digisto blog", href: "/blog/rss.xml" }],
    }
  },
  component: PostRoute,
})

function PostRoute() {
  const post = Route.useLoaderData()
  return post ? <PostPage post={post} /> : <NotFound />
}

const gutter = "px-4 sm:px-10"

function PostPage({ post }: { post: Post }) {
  return (
    <main className="flex-1">
      <header className={cn(gutter, "border-b pt-16 pb-12 sm:pt-24")}>
        <nav aria-label="Breadcrumb" className="flex items-center gap-2 text-sm text-muted-foreground">
          <Link to="/blog" className="transition-colors hover:text-foreground">
            Blog
          </Link>
          <span aria-hidden="true">/</span>
          <span className="text-foreground">{post.category}</span>
        </nav>
        <h1 className="mt-8 max-w-3xl text-[32px] leading-[1.15] font-medium tracking-[-0.035em] text-balance sm:text-[42px]">
          {post.title}
        </h1>
        <p className="mt-5 max-w-2xl text-[17px] leading-[1.55] font-medium tracking-[-0.01em] text-pretty">{post.description}</p>
        <dl className="mt-12 flex flex-wrap gap-x-12 gap-y-5 text-sm">
          <Meta label="Published">
            <time dateTime={post.date}>{formatDate(post.date)}</time>
          </Meta>
          <Meta label="Category">{post.category}</Meta>
          <Meta label="Read time">{post.minutes} min</Meta>
          <Meta label="Author">
            {post.author.url ? (
              <a href={post.author.url} className="transition-colors hover:text-foreground">
                {post.author.name}
              </a>
            ) : (
              post.author.name
            )}
          </Meta>
        </dl>
      </header>

      <div className="lg:grid lg:grid-cols-[minmax(0,1fr)_20rem] xl:grid-cols-[minmax(0,1fr)_22rem]">
        <article className={cn(gutter, "min-w-0 pt-12 pb-20 lg:border-r")}>
          <div className="max-w-[46rem]">
            <DocContent html={post.html} className="prose-blog" />
            <footer className="mt-16 flex flex-wrap items-center justify-between gap-4 border-t pt-6 text-sm">
              <Link to="/blog" className="flex items-center gap-1.5 text-muted-foreground transition-colors hover:text-foreground">
                <ArrowLeftIcon className="size-3.5" /> All posts
              </Link>
              <a href={post.editUrl} className="text-muted-foreground transition-colors hover:text-foreground">
                Edit this post on GitHub
              </a>
            </footer>
          </div>
        </article>

        <aside className="hidden lg:block">
          <div className="sticky top-14 flex max-h-[calc(100svh-3.5rem)] flex-col overflow-y-auto text-sm">
            {post.toc.length > 0 && <OnThisPage post={post} />}
            <section className="border-b border-dashed px-8 py-6">
              <h2 className="font-medium">Written by</h2>
              <div className="mt-4 flex items-center gap-3">
                {post.author.avatar && <img src={post.author.avatar} alt="" width={40} height={40} className="size-10 rounded-full bg-muted" />}
                <span>{post.author.name}</span>
              </div>
            </section>
            <Share post={post} />
          </div>
        </aside>
      </div>
    </main>
  )
}

function Meta({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div>
      <dt className="font-medium">{label}</dt>
      <dd className="mt-1 text-muted-foreground">{children}</dd>
    </div>
  )
}

function OnThisPage({ post }: { post: Post }) {
  const active = useActiveHeading(post.toc)
  return (
    <nav aria-label="On this page" className="border-b border-dashed py-6">
      <h2 className="px-8 font-medium">On this page</h2>
      <ul className="mt-3">
        {post.toc.map((h) => (
          <li key={h.id}>
            <a
              href={`#${h.id}`}
              data-active={active === h.id || undefined}
              className="-ml-px block border-l-2 border-transparent px-8 py-1.5 leading-5 text-muted-foreground transition-colors hover:text-foreground data-active:border-foreground data-active:text-foreground"
            >
              {h.text}
            </a>
          </li>
        ))}
      </ul>
    </nav>
  )
}

const shareButton = "flex size-8 items-center justify-center rounded-md text-muted-foreground transition-colors hover:bg-muted hover:text-foreground"

function Share({ post }: { post: Post }) {
  const [copied, setCopied] = React.useState(false)
  const url = `${site.url}/blog/${post.slug}`
  return (
    <section className="px-8 py-6">
      <h2 className="font-medium">Share this post</h2>
      <div className="mt-3 -ml-2 flex gap-1">
        <a href={`https://x.com/intent/post?text=${encodeURIComponent(post.title)}&url=${encodeURIComponent(url)}`} aria-label="Share on X" className={shareButton}>
          <XIcon className="size-3.5" />
        </a>
        <button
          type="button"
          aria-label="Copy link"
          className={shareButton}
          onClick={() =>
            void copyText(url).then((ok) => {
              if (!ok) return
              setCopied(true)
              setTimeout(() => setCopied(false), copiedFor)
            })
          }
        >
          {copied ? <CheckIcon className="size-3.5 text-brand-ink" /> : <LinkIcon className="size-3.5" />}
        </button>
      </div>
    </section>
  )
}