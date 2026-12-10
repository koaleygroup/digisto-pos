export const site = {
  name: "Digisto",
  url: "https://digisto.app",
  title: "Digisto — Counter sales, stock, and credit in one till",
  tagline: "Counter sales, stock, and credit in one till.",
  description:
    "Digisto is a point of sale and inventory desktop app for shops. Ring up sales, receive stock, keep credit customers and their repayments, and review the books, all on one till that keeps its data on the machine.",
  repo: "https://github.com/codeartstudios/digisto-app",
  releases: "https://github.com/codeartstudios/digisto-app/releases",
  company: { name: "Koaley Group", url: "https://koaleygroup.dev" },
  productPage: "https://digisto.koaleygroup.dev",
  author: { name: "Allan Koech", github: "allankoechke" },
}

/** The file name the release workflow publishes for a version. */
export function appImageName(version: string) {
  return `Digisto-POS-${version}-x86_64.AppImage`
}

/** The download URL of a version's AppImage on GitHub Releases. */
export function appImageUrl(version: string) {
  return `${site.releases}/download/v${version}/${appImageName(version)}`
}

/** A version with a suffix, as 0.27.0-beta.1, is a pre-release. */
export const isPrerelease = (version: string) => version.includes("-")
