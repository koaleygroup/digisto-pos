// The latest Digisto release, fetched from GitHub at build time so the site
// shows what users can download regardless of the branch being built. The
// site advertises the newest release including pre-releases (-beta.N), since
// Digisto is in alpha and every build ships as one. Falls back to the version
// in the repository's sources when GitHub cannot be reached.

import fs from "node:fs"
import path from "node:path"

const defaultRepo = "codeartstudios/digisto-app"
const semver = /^v?(\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]*[0-9A-Za-z])?)$/

export interface FetchVersionOptions {
  /** Repository in "owner/name" form. Defaults to "codeartstudios/digisto-app". */
  repo?: string
  /** Version to use if GitHub cannot be reached. */
  fallback?: string
  /** Per-request timeout in milliseconds. Defaults to 5000. */
  timeoutMs?: number
  /** Environment variables checked for GITHUB_TOKEN / GH_TOKEN. */
  env?: Record<string, string | undefined>
  /** Custom fetch implementation, for tests. */
  fetch?: (input: string, init?: RequestInit) => Promise<Response>
  /** Warning logger when falling back, for tests. */
  warn?: (message: string) => void
}

/**
 * The version in the repository: DIGISTO_VERSION in src/config.hpp (generated
 * by CMake), else the project() version of CMakeLists.txt.
 */
export function readLocalDigistoVersion(repoDir: string): string | undefined {
  const read = (file: string) => {
    try {
      return fs.readFileSync(path.join(repoDir, file), "utf8")
    } catch {
      return ""
    }
  }
  const fromConfig = /#define\s+DIGISTO_VERSION\s+"([^"]+)"/.exec(read("src/config.hpp"))?.[1]
  const fromCmake = /project\s*\(\s*\w+\s+VERSION\s+([0-9][0-9A-Za-z.-]*)/i.exec(read("CMakeLists.txt"))?.[1]
  return parseVersion(fromConfig) ?? parseVersion(fromCmake)
}

/** Extracts a bare semver string (without a leading "v") from a tag or version. */
export function parseVersion(raw: unknown): string | undefined {
  if (typeof raw !== "string") return undefined
  return semver.exec(raw.trim())?.[1]
}

/**
 * Fetches the newest Digisto release, pre-releases included, from the GitHub
 * Releases API, and falls back to `options.fallback`. Throws when neither
 * gives a version: the site never ships without one.
 */
export async function fetchLatestDigistoVersion(options: FetchVersionOptions = {}): Promise<string> {
  const repo = options.repo ?? defaultRepo
  const timeoutMs = options.timeoutMs ?? 5_000
  const env = options.env ?? process.env
  const doFetch = options.fetch ?? globalThis.fetch
  const warn = options.warn ?? ((message: string) => console.warn(message))

  const errors: string[] = []

  try {
    const headers: Record<string, string> = {
      Accept: "application/vnd.github+json",
      "User-Agent": "digisto-website",
    }
    const token = env.GITHUB_TOKEN || env.GH_TOKEN
    if (token) headers.Authorization = `Bearer ${token}`

    // /releases/latest skips pre-releases; the first of the list is the newest of all.
    const res = await doFetch(`https://api.github.com/repos/${repo}/releases?per_page=1`, {
      headers,
      signal: AbortSignal.timeout(timeoutMs),
    })
    if (res.ok) {
      const data = (await res.json()) as { tag_name?: unknown }[]
      const version = parseVersion(data[0]?.tag_name)
      if (version) return version
      errors.push(data.length ? `GitHub API returned unexpected tag_name: ${JSON.stringify(data[0]?.tag_name)}` : "GitHub has no releases yet")
    } else {
      errors.push(`GitHub API returned ${res.status}`)
    }
  } catch (err) {
    errors.push(`GitHub API failed: ${err instanceof Error ? err.message : String(err)}`)
  }

  if (options.fallback) {
    warn(`Failed to fetch latest Digisto version (${errors.join("; ")}); falling back to ${options.fallback}`)
    return options.fallback
  }
  throw new Error(`No Digisto version: ${errors.join("; ")}, and none in src/config.hpp or CMakeLists.txt`)
}
