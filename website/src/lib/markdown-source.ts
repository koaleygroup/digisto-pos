// Rules shared by the HTML pages and the Markdown downloads.
import path from "node:path"
import type { Root } from "mdast"

export interface LinkOptions {
  docsDir: string
  repoDir: string
  repoUrl: string
  /** Where the docs are published: "/docs". */
  basePath?: string
}

/** README.md is the directory's page; other files keep their path. */
export function slugOf(file: string) {
  const name = file.replace(/\.md$/, "").split(path.sep).join("/")
  return name === "README" ? "" : name.replace(/\/README$/, "")
}

/** Repository-only blocks stay on GitHub, outside all published formats. */
export function omitRepositoryOnly(tree: Root) {
  let hidden = false
  tree.children = tree.children.filter((node) => {
    if (node.type === "html") {
      const marker = node.value.trim()
      if (marker === "<!-- repository-only:start -->" || marker === "<!-- repository-only:end -->") {
        hidden = marker === "<!-- repository-only:start -->"
        return false
      }
    }
    return !hidden
  })
}

const appImageVersion = /(Digisto-POS-)\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]*[0-9A-Za-z])?(-x86_64\.AppImage)/g
const releaseTagVersion = /(\/releases\/download\/v)\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]*[0-9A-Za-z])?\//g

/** Rewrites the version pinned in AppImage file names and release download URLs in docs to the given version. */
export function rewriteAppVersion(source: string, version?: string): string {
  if (!version) return source
  return source.replace(appImageVersion, `$1${version}$2`).replace(releaseTagVersion, `$1${version}/`)
}

/** @deprecated Use rewriteAppVersion. */
export const rewriteCliVersion = rewriteAppVersion

/** Files of the docs that are not pages, as images/dashboard.png, published beside them. */
export const isDocsAsset = (file: string) => /\.(png|jpe?g|gif|webp|svg)$/i.test(file)

/** Links between docs stay on the site; links to repository files go to GitHub. */
export function rewriteHref(href: string, file: string, links: LinkOptions, markdown = false) {
  if (/^[a-z][a-z0-9+.-]*:|^\/\/|^#|^\//i.test(href)) return href
  const end = href.search(/[?#]/)
  const target = end < 0 ? href : href.slice(0, end)
  const suffix = end < 0 ? "" : href.slice(end)
  const abs = path.resolve(path.dirname(file), decodeURIComponent(target))
  const rel = path.relative(links.docsDir, abs)
  const inDocs = !rel.startsWith("..") && !path.isAbsolute(rel)
  if (inDocs && abs.endsWith(".md")) {
    const slug = slugOf(rel)
    return (links.basePath ?? "/docs") + (slug ? `/${slug}` : "") + (markdown ? ".md" : "") + suffix
  }
  if (inDocs && isDocsAsset(abs)) return `${links.basePath ?? "/docs"}/${rel.split(path.sep).join("/")}${suffix}`
  const repoPath = path.relative(links.repoDir, abs).split(path.sep).join("/")
  return `${links.repoUrl}/${path.extname(abs) ? "blob" : "tree"}/main/${repoPath}${suffix}`
}
