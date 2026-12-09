#!/usr/bin/env python3
"""Write GitHub release notes for a tag from commits since the previous tag.

Prints "prerelease" or "release" on stdout. The notes file is the changelog
itself: every commit subject since the previous tag, grouped by area.
"""

import re
import subprocess
import sys
from collections import defaultdict

GROUPS = (
    "Features",
    "Fixes",
    "Interface",
    "Backend",
    "Build",
    "Maintenance",
    "Other",
)

PREFIX_GROUP = {
    "feat": "Features",
    "feature": "Features",
    "fix": "Fixes",
    "bug": "Fixes",
    "bugfix": "Fixes",
    "hotfix": "Fixes",
    "ui": "Interface",
    "ux": "Interface",
    "mb": "Backend",
    "ci": "Build",
    "build": "Build",
    "deps": "Build",
    "config": "Maintenance",
    "cleanup": "Maintenance",
    "refactor": "Maintenance",
    "chore": "Maintenance",
    "docs": "Maintenance",
    "style": "Maintenance",
}

PRE_RELEASE = re.compile(
    r"(?i)(?:^|[._-])(alpha|beta|rc|pre|preview|dev)\d*(?:[._-]|$)"
)
SUBJECT = re.compile(r"^([A-Za-z][A-Za-z0-9-]*)\s*:\s*(.+)$")


def git(*args: str) -> str:
    result = subprocess.run(
        ["git", *args],
        check=True,
        capture_output=True,
        text=True,
    )
    return result.stdout


def previous_tag(tag: str) -> str:
    """Nearest tag strictly before this one, or empty for the first release."""
    if subprocess.run(
        ["git", "rev-parse", "-q", "--verify", f"refs/tags/{tag}"],
        capture_output=True,
        text=True,
    ).returncode == 0:
        end = f"refs/tags/{tag}"
    else:
        end = "HEAD"
    parent = subprocess.run(
        ["git", "rev-parse", "-q", "--verify", f"{end}^"],
        capture_output=True,
        text=True,
    )
    if parent.returncode != 0:
        return ""
    described = subprocess.run(
        ["git", "describe", "--tags", "--abbrev=0", f"{end}^"],
        capture_output=True,
        text=True,
    )
    if described.returncode != 0:
        return ""
    return described.stdout.strip()


def group_for(prefix: str) -> str:
    if prefix in PREFIX_GROUP:
        return PREFIX_GROUP[prefix]
    if prefix.startswith("mb-"):
        return "Backend"
    return "Other"


def commits(revision_range: str) -> list[tuple[str, str, str]]:
    raw = git(
        "log",
        "--no-merges",
        "--format=%h%x1f%s%x1f%b%x1e",
        revision_range,
    )
    found = []
    for record in raw.split("\x1e"):
        record = record.strip("\n")
        if not record.strip():
            continue
        parts = record.split("\x1f", 2)
        if len(parts) < 2:
            continue
        sha, subject = parts[0].strip(), parts[1].strip()
        body = parts[2].strip() if len(parts) > 2 else ""
        if subject:
            found.append((sha, subject, body))
    return found


def render(tag: str, prev: str, entries: list[tuple[str, str, str]]) -> str:
    lines = [f"## Digisto POS {tag}", ""]
    if PRE_RELEASE.search(tag):
        lines.append(f"Pre-release `{tag}`.")
        lines.append("")
    if prev:
        lines.append(f"Changes since `{prev}`.")
    else:
        lines.append("Changes in the first tagged version.")
    lines.append("")

    grouped: dict[str, list[str]] = defaultdict(list)
    for sha, subject, body in entries:
        match = SUBJECT.match(subject)
        if match:
            group = group_for(match.group(1).lower())
            summary = match.group(2).strip()
        else:
            group = "Other"
            summary = subject
        item = [f"- {summary} (`{sha}`)"]
        if body:
            for body_line in body.splitlines():
                item.append(f"  {body_line}" if body_line else "")
        grouped[group].append("\n".join(item))

    if not entries:
        lines.append("No changes since the previous tag.")
        lines.append("")
    else:
        for name in GROUPS:
            items = grouped.get(name)
            if not items:
                continue
            lines.append(f"### {name}")
            lines.append("")
            lines.extend(items)
            lines.append("")

    return "\n".join(lines).rstrip() + "\n"


def main() -> int:
    if len(sys.argv) != 3:
        print(f"usage: {sys.argv[0]} TAG NOTES_FILE", file=sys.stderr)
        return 2
    tag, notes_path = sys.argv[1], sys.argv[2]
    prev = previous_tag(tag)
    if subprocess.run(
        ["git", "rev-parse", "-q", "--verify", f"refs/tags/{tag}"],
        capture_output=True,
    ).returncode == 0:
        end = f"refs/tags/{tag}"
    else:
        end = "HEAD"
    revision_range = f"{prev}..{end}" if prev else end
    text = render(tag, prev, commits(revision_range))
    with open(notes_path, "w", encoding="utf-8") as handle:
        handle.write(text)
    print("prerelease" if PRE_RELEASE.search(tag) else "release")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
