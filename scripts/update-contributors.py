#!/usr/bin/env python3
"""Refresh the human contributors avatar table across all FanBar README files."""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import html
import json
from pathlib import Path
import subprocess
from urllib.parse import parse_qsl, urlencode, urlsplit, urlunsplit

START_MARKER = "<!-- CONTRIBUTORS:START -->"
END_MARKER = "<!-- CONTRIBUTORS:END -->"
DEFAULT_COLUMNS = 7
AVATAR_SIZE = 64
AVATAR_FETCH_SIZE = 128

README_FILES = (
    "README.md",
    "README.zh-CN.md",
    "README.zh-TW.md",
    "README.ja.md",
    "README.ko.md",
    "README.fr.md",
    "README.ru.md",
    "README.de.md",
)

# Known AI coding agents and CI/automation accounts that may appear as regular
# GitHub User accounts (for example via Co-Authored-By trailers or integrations).
EXCLUDED_LOGINS = frozenset(
    {
        # AI coding agents / model accounts
        "aider",
        "amazon-q-developer",
        "amp-code",
        "anthropic",
        "anthropic-ai",
        "antigravity",
        "chatgpt-codex-connector",
        "claude",
        "claude-bot",
        "claude-code",
        "coderabbitai",
        "codex",
        "cognition-ai",
        "copilot",
        "copilot-swe-agent",
        "cursor",
        "cursor-agent",
        "cursor-bot",
        "cursoragent",
        "devin",
        "devin-ai-integration",
        "factory-droid",
        "gemini-code-assist",
        "github-copilot",
        "google-labs-jules",
        "jules-bot",
        "openai",
        "openai-codex",
        "opencode",
        "qodo-merge-pro",
        "sourcery-ai",
        "sweep-ai",
        "windsurf",
        # Automation / CI accounts and GitHub placeholder for deleted users
        "allcontributors",
        "codecov",
        "dependabot",
        "dependabot-preview",
        "ghost",
        "github-actions",
        "greenkeeper",
        "mergify",
        "pre-commit-ci",
        "renovate",
        "renovate-bot",
        "snyk-bot",
        "web-flow",
    }
)


@dataclass(frozen=True)
class Contributor:
    login: str
    html_url: str
    avatar_url: str
    contributions: int
    merged_prs: int = 0


def is_excluded_contributor(
    user: dict | None,
    extra_excludes: frozenset[str] = frozenset(),
) -> bool:
    """Return True when a GitHub user record represents a bot, AI, or invalid account."""
    if not isinstance(user, dict):
        return True

    login = (user.get("login") or "").strip()
    if not login:
        return True

    account_type = (user.get("type") or "").strip().lower()
    if account_type != "user":
        return True

    lowered = login.lower()
    if lowered.endswith("[bot]"):
        return True
    if lowered in EXCLUDED_LOGINS or lowered in extra_excludes:
        return True

    if not user.get("avatar_url") or not user.get("html_url"):
        return True

    return False


def collect_human_contributors(
    contributor_pages: list[list[dict]],
    pull_pages: list[list[dict]],
    extra_excludes: frozenset[str] = frozenset(),
) -> list[Contributor]:
    """Merge GitHub contributors and merged PR authors, excluding bots and AI accounts."""
    merged: dict[str, dict] = {}

    for page in contributor_pages:
        for entry in page:
            if is_excluded_contributor(entry, extra_excludes):
                continue
            key = entry["login"].lower()
            merged[key] = {
                "login": entry["login"],
                "html_url": entry["html_url"],
                "avatar_url": entry["avatar_url"],
                "contributions": int(entry.get("contributions") or 0),
                "merged_prs": 0,
            }

    for page in pull_pages:
        for pr in page:
            if not pr.get("merged_at"):
                continue
            author = pr.get("user")
            if is_excluded_contributor(author, extra_excludes):
                continue
            key = author["login"].lower()
            if key in merged:
                merged[key]["merged_prs"] += 1
            else:
                merged[key] = {
                    "login": author["login"],
                    "html_url": author["html_url"],
                    "avatar_url": author["avatar_url"],
                    "contributions": 0,
                    "merged_prs": 1,
                }

    contributors = [
        Contributor(
            login=item["login"],
            html_url=item["html_url"],
            avatar_url=item["avatar_url"],
            contributions=max(item["contributions"], item["merged_prs"]),
            merged_prs=item["merged_prs"],
        )
        for item in merged.values()
    ]
    contributors.sort(key=lambda item: (-item.contributions, -item.merged_prs, item.login.lower()))
    return contributors


def sized_avatar_url(avatar_url: str, size: int = AVATAR_FETCH_SIZE) -> str:
    """Ensure the GitHub avatar URL requests an explicit crisp pixel size."""
    parts = urlsplit(avatar_url)
    params = [(k, v) for k, v in parse_qsl(parts.query, keep_blank_values=True) if k != "s"]
    params.append(("s", str(size)))
    return urlunsplit((parts.scheme, parts.netloc, parts.path, urlencode(params), parts.fragment))


def render_contributors_table(
    contributors: list[Contributor],
    columns: int = DEFAULT_COLUMNS,
) -> str:
    """Render an HTML avatar grid suitable for GitHub-flavored Markdown."""
    if not contributors:
        raise ValueError("Refusing to render an empty contributors table")
    if columns < 1:
        raise ValueError("columns must be at least 1")

    lines = ["<table>"]
    for start in range(0, len(contributors), columns):
        lines.append("  <tr>")
        for contributor in contributors[start : start + columns]:
            login = html.escape(contributor.login, quote=True)
            profile_url = html.escape(contributor.html_url, quote=True)
            avatar_url = html.escape(sized_avatar_url(contributor.avatar_url), quote=True)
            lines.extend(
                [
                    '    <td align="center">',
                    f'      <a href="{profile_url}">',
                    f'        <img src="{avatar_url}" width="{AVATAR_SIZE}" height="{AVATAR_SIZE}" alt="{login}"><br>',
                    f"        <sub><b>{login}</b></sub>",
                    "      </a>",
                    "    </td>",
                ]
            )
        lines.append("  </tr>")
    lines.append("</table>")
    return "\n".join(lines)


def replace_contributors_block(markdown: str, table_html: str) -> str:
    """Replace the block delimited by START_MARKER and END_MARKER."""
    start_count = markdown.count(START_MARKER)
    end_count = markdown.count(END_MARKER)
    if start_count != 1 or end_count != 1:
        raise ValueError(
            f"Expected exactly one {START_MARKER} and {END_MARKER} marker "
            f"(found {start_count} start, {end_count} end)"
        )

    start_index = markdown.index(START_MARKER)
    end_index = markdown.index(END_MARKER)
    if end_index < start_index:
        raise ValueError(f"{END_MARKER} appears before {START_MARKER}")

    prefix = markdown[: start_index + len(START_MARKER)]
    suffix = markdown[end_index:]
    return f"{prefix}\n{table_html}\n{suffix}"


def update_readme_files(
    root: Path,
    table_html: str,
    files: tuple[str, ...] = README_FILES,
    check_only: bool = False,
) -> list[Path]:
    """Update every README under root and return the list of paths that changed."""
    changed: list[Path] = []
    for relative in files:
        path = root / relative
        original = path.read_text(encoding="utf-8")
        updated = replace_contributors_block(original, table_html)
        if updated != original:
            changed.append(path)
            if not check_only:
                path.write_text(updated, encoding="utf-8")
    return changed


def fetch_github_pages(endpoint: str) -> list[list[dict]]:
    """Call gh api with pagination and return the list of JSON pages."""
    response = subprocess.run(
        ["gh", "api", "--paginate", "--slurp", endpoint],
        check=False,
        capture_output=True,
        text=True,
    )
    if response.returncode != 0:
        detail = (response.stderr or "").strip() or "no error output"
        raise RuntimeError(f"gh api {endpoint} failed with exit code {response.returncode}: {detail}")
    pages = json.loads(response.stdout)
    if not isinstance(pages, list):
        raise ValueError(f"Expected JSON list of pages from {endpoint}")
    return pages


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", default="helson-lin/FanBar")
    parser.add_argument(
        "--root",
        type=Path,
        default=Path(__file__).resolve().parents[1],
        help="Repository root containing the README files",
    )
    parser.add_argument("--columns", type=int, default=DEFAULT_COLUMNS)
    parser.add_argument(
        "--exclude",
        action="append",
        default=[],
        help="Additional GitHub login to exclude (repeatable)",
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="Check whether README files are up to date without modifying them",
    )
    args = parser.parse_args()

    extra_excludes = frozenset(login.strip().lower() for login in args.exclude if login.strip())
    contributor_pages = fetch_github_pages(f"repos/{args.repo}/contributors?per_page=100")
    pull_pages = fetch_github_pages(f"repos/{args.repo}/pulls?state=closed&per_page=100")
    contributors = collect_human_contributors(contributor_pages, pull_pages, extra_excludes)
    table_html = render_contributors_table(contributors, columns=args.columns)
    changed = update_readme_files(args.root, table_html, check_only=args.check)

    logins = ", ".join(c.login for c in contributors)
    print(f"Human contributors ({len(contributors)}): {logins}")
    if changed:
        action = "Out of date" if args.check else "Updated"
        print(f"{action}: {', '.join(path.name for path in changed)}")
        if args.check:
            return 1
    else:
        print("All README contributor tables are already up to date.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
