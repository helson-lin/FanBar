from __future__ import annotations

import importlib.util
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

SPEC = importlib.util.spec_from_file_location(
    "update_contributors",
    Path(__file__).resolve().parents[1] / "scripts/update-contributors.py",
)
MODULE = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
sys.modules[SPEC.name] = MODULE
SPEC.loader.exec_module(MODULE)


def make_user(login: str, user_id: int, account_type: str = "User", contributions: int | None = None) -> dict:
    user = {
        "login": login,
        "id": user_id,
        "type": account_type,
        "avatar_url": f"https://avatars.githubusercontent.com/u/{user_id}?v=4",
        "html_url": f"https://github.com/{login}",
    }
    if contributions is not None:
        user["contributions"] = contributions
    return user


def lists_login(block: str, login: str) -> bool:
    """Match the exact profile link so logins sharing a prefix are not confused."""
    return f'href="https://github.com/{login.lower()}"' in block.lower()


class UpdateContributorsTests(unittest.TestCase):
    def test_excludes_bots_and_ai_accounts_while_keeping_human_pr_authors(self):
        contributor_pages = [
            [
                make_user("helson-lin", 84565447, contributions=188),
                make_user("github-actions[bot]", 41898282, account_type="Bot", contributions=8),
                make_user("claude", 81847, account_type="User", contributions=128),
                make_user("cursoragent", 199161495, account_type="User", contributions=11),
                make_user("anaveto", 30415728, contributions=3),
                make_user("mliemm", 57231635, contributions=1),
                make_user("ivLis-Studio", 25863234, contributions=1),
            ]
        ]
        pull_pages = [
            [
                {"merged_at": "2026-01-01T00:00:00Z", "user": make_user("Hisn00w", 212549348)},
                {"merged_at": "2026-01-02T00:00:00Z", "user": make_user("copilot-swe-agent", 999)},
                {"merged_at": None, "user": make_user("unmerged-author", 1000)},
                {"merged_at": "2026-01-03T00:00:00Z", "user": make_user("helson-lin", 84565447)},
                {"merged_at": "2026-01-04T00:00:00Z", "user": make_user("anaveto", 30415728)},
            ]
        ]

        contributors = MODULE.collect_human_contributors(contributor_pages, pull_pages)

        self.assertEqual(
            [c.login for c in contributors],
            ["helson-lin", "anaveto", "Hisn00w", "ivLis-Studio", "mliemm"],
        )

    def test_extra_excludes_are_case_insensitive(self):
        contributor_pages = [
            [
                make_user("helson-lin", 1, contributions=10),
                make_user("CustomAIHelper", 2, contributions=5),
            ]
        ]
        contributors = MODULE.collect_human_contributors(
            contributor_pages,
            [],
            extra_excludes=frozenset({"customaihelper"}),
        )
        self.assertEqual([c.login for c in contributors], ["helson-lin"])

    def test_render_table_wraps_rows_and_sets_avatar_size(self):
        contributors = [
            MODULE.Contributor(
                login=f"user-{i}",
                html_url=f"https://github.com/user-{i}",
                avatar_url=f"https://avatars.githubusercontent.com/u/{i}?v=4",
                contributions=10 - i,
            )
            for i in range(1, 5)
        ]

        rendered = MODULE.render_contributors_table(contributors, columns=2)

        self.assertEqual(rendered.count("<tr>"), 2)
        self.assertEqual(rendered.count('<td align="center">'), 4)
        self.assertIn("https://avatars.githubusercontent.com/u/1?v=4&amp;s=128", rendered)
        self.assertIn('width="64" height="64" alt="user-1"', rendered)

    def test_empty_contributors_list_is_rejected(self):
        with self.assertRaises(ValueError):
            MODULE.render_contributors_table([])

    def test_replace_contributors_block_updates_only_marked_region(self):
        original = (
            "## Contributors\n\n"
            f"{MODULE.START_MARKER}\nold\n{MODULE.END_MARKER}\n"
            "Trailing text\n"
        )
        updated = MODULE.replace_contributors_block(original, "<table></table>")
        self.assertEqual(
            updated,
            "## Contributors\n\n"
            f"{MODULE.START_MARKER}\n<table></table>\n{MODULE.END_MARKER}\n"
            "Trailing text\n",
        )

    def test_replace_contributors_block_rejects_missing_or_inverted_markers(self):
        with self.assertRaises(ValueError):
            MODULE.replace_contributors_block("no markers here", "<table></table>")
        with self.assertRaises(ValueError):
            MODULE.replace_contributors_block(
                f"{MODULE.END_MARKER}\n{MODULE.START_MARKER}",
                "<table></table>",
            )

    def test_update_readme_files_supports_check_only_mode(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            readme = root / "README.md"
            original = f"{MODULE.START_MARKER}\nold\n{MODULE.END_MARKER}\n"
            readme.write_text(original, encoding="utf-8")

            changed = MODULE.update_readme_files(root, "<table>new</table>", files=("README.md",), check_only=True)
            self.assertEqual(changed, [readme])
            self.assertEqual(readme.read_text(encoding="utf-8"), original)

            changed = MODULE.update_readme_files(root, "<table>new</table>", files=("README.md",), check_only=False)
            self.assertEqual(changed, [readme])
            self.assertIn("<table>new</table>", readme.read_text(encoding="utf-8"))

    def test_repository_readmes_all_have_markers_and_no_ai_entries(self):
        repo_root = Path(__file__).resolve().parents[1]
        for filename in MODULE.README_FILES:
            content = (repo_root / filename).read_text(encoding="utf-8")
            self.assertEqual(content.count(MODULE.START_MARKER), 1, f"{filename} missing start marker")
            self.assertEqual(content.count(MODULE.END_MARKER), 1, f"{filename} missing end marker")
            start = content.index(MODULE.START_MARKER)
            end = content.index(MODULE.END_MARKER)
            block = content[start:end].lower()
            for ai_login in ("claude", "cursoragent", "github-actions[bot]", "copilot"):
                self.assertFalse(lists_login(block, ai_login), f"{filename} must not list {ai_login}")

    def test_ai_login_check_does_not_flag_human_logins_sharing_a_prefix(self):
        block = '<a href="https://github.com/claude-dev">claude-dev</a>'
        self.assertFalse(lists_login(block, "claude"))
        self.assertTrue(lists_login(block, "claude-dev"))
        self.assertTrue(lists_login('<a href="https://github.com/Claude">', "claude"))
        self.assertTrue(lists_login('<a href="https://github.com/Claude">', "Claude"))

    def test_excludes_ghost_placeholder_account(self):
        contributor_pages = [[make_user("helson-lin", 1, contributions=10)]]
        pull_pages = [[{"merged_at": "2026-01-01T00:00:00Z", "user": make_user("ghost", 10137)}]]
        contributors = MODULE.collect_human_contributors(contributor_pages, pull_pages)
        self.assertEqual([c.login for c in contributors], ["helson-lin"])

    def test_fetch_github_pages_reports_gh_stderr_on_failure(self):
        failed = mock.Mock(returncode=1, stdout="", stderr="HTTP 403: API rate limit exceeded\n")
        with mock.patch.object(MODULE.subprocess, "run", return_value=failed):
            with self.assertRaises(RuntimeError) as raised:
                MODULE.fetch_github_pages("repos/example/repo/contributors")
        self.assertIn("API rate limit exceeded", str(raised.exception))
        self.assertIn("exit code 1", str(raised.exception))


if __name__ == "__main__":
    unittest.main()
