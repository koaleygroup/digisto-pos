// Markdown to HTML, on the server at build time: GitHub-flavored markdown,
// heading anchors that match GitHub's, links rewritten for the site, and code
// highlighted by Shiki for both color schemes.

import GithubSlugger from "github-slugger"
import type { Element, ElementContent, Root, RootContent } from "hast"
import type { Root as MdRoot } from "mdast"
import { toString } from "hast-util-to-string"
import rehypeStringify from "rehype-stringify"
import remarkGfm from "remark-gfm"
import remarkParse from "remark-parse"
import remarkRehype from "remark-rehype"
import { createHighlighter, type Highlighter } from "shiki"
import { unified } from "unified"
import { visit } from "unist-util-visit"

import type { TocItem } from "@/lib/docs"
import { omitRepositoryOnly, rewriteHref, type LinkOptions } from "@/lib/markdown-source"

export { slugOf } from "@/lib/markdown-source"

/** The text of a page under one heading, for search. */
export interface Section {
  id: string
  heading: string
  text: string
}

export interface RenderedMarkdown {
  title: string
  /** The first paragraph, as text. */
  lead: string
  html: string
  toc: TocItem[]
  sections: Section[]
}

const themes = { light: "github-light-default", dark: "github-dark-default" } as const

let highlighter: Promise<Highlighter> | undefined
function getHighlighter() {
  highlighter ??= createHighlighter({
    themes: Object.values(themes),
    langs: ["sh", "json", "ini", "cpp", "cmake", "qml", "yaml", "ts", "js"],
  })
  return highlighter
}

export async function renderMarkdown(source: string, file: string, links: LinkOptions): Promise<RenderedMarkdown> {
  const shiki = await getHighlighter()
  const out: RenderedMarkdown = { title: "", lead: "", html: "", toc: [], sections: [] }
  const processor = unified()
    .use(remarkParse)
    .use(remarkGfm)
    .use(() => omitRepositoryOnly)
    .use(() => directives)
    .use(remarkRehype)
    .use(() => (tree: Root) => transform(tree, out, shiki, file, links))
    .use(rehypeStringify)
  out.html = String(await processor.process(source))
  return out
}

function transform(tree: Root, out: RenderedMarkdown, shiki: Highlighter, file: string, links: LinkOptions) {
  const slugger = new GithubSlugger()
  let section: Section = { id: "", heading: "", text: "" }
  out.sections.push(section)

  // Headings are top-level, so one pass finds the title, the table of
  // contents and the sections in document order.
  tree.children = tree.children.flatMap((node): RootContent[] => {
    if (node.type !== "element") return [node]
    const depth = headingDepth(node)
    if (depth === 1 && !out.title) {
      out.title = section.heading = toString(node)
      slugger.slug(out.title) // GitHub counts the title in its anchors too
      return []
    }
    if (depth >= 2) {
      const text = toString(node)
      const id = slugger.slug(text)
      node.properties.id = id
      if (!containsLink(node)) {
        node.children = [{ type: "element", tagName: "a", properties: { href: `#${id}` }, children: node.children }]
      }
      if (depth <= 3) {
        out.toc.push({ id, text, depth })
        section = { id, heading: text, text: "" }
        out.sections.push(section)
      }
      return [node]
    }
    const text = toString(node).replace(/\s+/g, " ").trim()
    if (node.tagName === "p" && !out.lead) out.lead = text
    if (node.tagName !== "pre") section.text += " " + text
    return [node]
  })
  for (const s of out.sections) s.text = s.text.trim()

  visit(tree, "element", (node, index, parent) => {
    if (node.tagName === "a" && typeof node.properties.href === "string") {
      rewriteLink(node, node.properties.href, file, links)
    }
    if (node.tagName === "img" && typeof node.properties.src === "string") {
      node.properties.src = rewriteHref(node.properties.src, file, links)
      node.properties.loading = "lazy"
    }
    if (!parent || index === undefined) return
    if (node.tagName === "pre") {
      parent.children[index] = codeBlock(node, shiki)
      return "skip"
    }
    if (node.tagName === "table") {
      parent.children[index] = { type: "element", tagName: "div", properties: { className: ["table-wrap"] }, children: [node] }
      return "skip"
    }
  })

  cardLists(tree)
}

const viz = /^<!--\s*viz\s+([\w-]+)\s*-->$/

/**
 * A comment `<!-- viz name -->`, which GitHub does not show, becomes a
 * placeholder that DocContent replaces with the React component of that name.
 */
function directives(tree: MdRoot) {
  visit(tree, "html", (node, index, parent) => {
    if (!parent || index === undefined) return
    const v = viz.exec(node.value.trim())
    if (!v) return
    // A node of its own type: remark-rehype makes it the element its data
    // names, where it drops HTML.
    parent.children[index] = {
      type: "uiViz",
      data: { hName: "div", hProperties: { dataViz: v[1] }, hChildren: [] },
    } as unknown as (typeof parent.children)[number]
  })
}

function headingDepth(node: Element) {
  const m = /^h([1-6])$/.exec(node.tagName)
  return m ? Number(m[1]) : 0
}

function containsLink(node: Element): boolean {
  return node.children.some((c) => c.type === "element" && (c.tagName === "a" || containsLink(c)))
}

function rewriteLink(node: Element, href: string, file: string, links: LinkOptions) {
  const rewritten = rewriteHref(href, file, links)
  node.properties.href = rewritten
  if (/^https?:/.test(rewritten)) node.properties.rel = ["noreferrer"]
}

/** The names code blocks show for the languages of their fences. */
const languageNames: Record<string, string> = {
  cmake: "CMake",
  cpp: "C++",
  ini: "INI",
  js: "JavaScript",
  json: "JSON",
  qml: "QML",
  sh: "Shell",
  ts: "TypeScript",
  yaml: "YAML",
}

/** Languages whose blocks are commands or plain text, whose lines are not numbered. */
const unnumbered = new Set(["sh", "powershell", "text"])

/**
 * A highlighted code block, as the home page's code windows: its language
 * and a copy button over its lines, numbered but for commands and text.
 * From remark-rehype's `<pre><code>`.
 */
function codeBlock(pre: Element, shiki: Highlighter): Element {
  const code = pre.children.find((c): c is Element => c.type === "element" && c.tagName === "code")
  const classes = (code?.properties.className as string[] | undefined) ?? []
  const lang = classes.find((c) => c.startsWith("language-"))?.slice("language-".length) ?? "text"
  const source = toString(code ?? pre).replace(/\n$/, "")
  const numbered = !unnumbered.has(lang) && source.includes("\n")
  return {
    type: "element",
    tagName: "div",
    properties: { className: ["code-block", "code-window"] },
    children: [
      {
        type: "element",
        tagName: "div",
        properties: { className: ["code-window-header"] },
        children: [
          {
            type: "element",
            tagName: "span",
            properties: { className: ["code-lang"], ariaHidden: "true" },
            children: lang === "text" ? [] : [{ type: "text", value: languageNames[lang] ?? lang }],
          },
          {
            type: "element",
            tagName: "button",
            properties: { type: "button", className: ["copy-button"], ariaLabel: "Copy code" },
            children: [
              icon("icon-copy", ["M8 8h12a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H10a2 2 0 0 1-2-2z", "M4 16a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2"]),
              icon("icon-check", ["M20 6 9 17l-5-5"]),
            ],
          },
        ],
      },
      {
        type: "element",
        tagName: "div",
        properties: { className: numbered ? ["code-window-body", "numbered"] : ["code-window-body"] },
        children: [highlight(shiki, source, lang)],
      },
    ],
  }
}

function icon(className: string, paths: string[]): Element {
  return {
    type: "element",
    tagName: "svg",
    properties: {
      className: [className],
      viewBox: "0 0 24 24",
      fill: "none",
      stroke: "currentColor",
      strokeWidth: "2",
      strokeLinecap: "round",
      strokeLinejoin: "round",
      ariaHidden: "true",
    },
    children: paths.map((d) => ({ type: "element", tagName: "path", properties: { d }, children: [] })),
  }
}

function highlight(shiki: Highlighter, code: string, lang: string): Element {
  const known = shiki.getLoadedLanguages().includes(lang)
  const root = shiki.codeToHast(code, { lang: known ? lang : "text", themes, defaultColor: false })
  const pre = root.children[0] as Element
  // The page styles the background, which Shiki's inline style would override.
  delete pre.properties.style
  delete pre.properties.tabindex
  return pre
}

/** Code highlighted for both color schemes, as HTML. */
export async function highlightCode(code: string, lang: string) {
  const pre = highlight(await getHighlighter(), code, lang)
  return unified().use(rehypeStringify).stringify({ type: "root", children: [pre] })
}

/** Lists of pages become cards: `- [Title](page.md): what it covers`. */
function cardLists(tree: Root) {
  tree.children = tree.children.map((node) => {
    if (node.type !== "element" || node.tagName !== "ul") return node
    const items = node.children.filter((c): c is Element => c.type === "element" && c.tagName === "li")
    const cards = items.map(card)
    if (!cards.every((c) => c !== undefined)) return node
    return { type: "element", tagName: "div", properties: { className: ["doc-cards"] }, children: cards }
  })
}

function card(li: Element): Element | undefined {
  const [first] = li.children.filter((c) => c.type !== "text" || c.value.trim())
  const inline = first?.type === "element" && first.tagName === "p" ? first.children : li.children
  const [head, ...rest] = inline
  // A page of the docs, then what it covers.
  if (head?.type !== "element" || head.tagName !== "a") return
  const href = head.properties.href
  if (typeof href !== "string" || !href.startsWith("/docs")) return
  if (rest[0]?.type !== "text" || !/^:/.test(rest[0].value)) return
  return {
    type: "element",
    tagName: "a",
    properties: { href, className: ["doc-card"] },
    children: [
      { type: "element", tagName: "span", properties: { className: ["doc-card-title"] }, children: head.children },
      { type: "element", tagName: "span", properties: { className: ["doc-card-description"] }, children: capitalize(rest) },
    ],
  }
}

/** Drops the ": " between a card's link and its description, and capitalizes the description. */
function capitalize(nodes: ElementContent[]): ElementContent[] {
  const [first, ...rest] = nodes
  if (first?.type !== "text") return nodes
  const value = first.value.replace(/^[\s:]+/, "")
  return [{ ...first, value: value.charAt(0).toUpperCase() + value.slice(1) }, ...rest]
}
