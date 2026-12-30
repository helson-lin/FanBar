from __future__ import annotations

import importlib.util
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import textwrap
import unittest
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parents[1]
WORKFLOW_PATH = REPO_ROOT / ".github/workflows/update-contributors.yml"

SPEC = importlib.util.spec_from_file_location(
    "update_contributors",
    REPO_ROOT / "scripts/update-contributors.py",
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


def extract_workflow_step_script(workflow_text: str, step_name: str) -> str:
    """Extract the multiline `run: |` bash script from a named workflow step."""
    lines = workflow_text.splitlines()
    step_header = f"- name: {step_name}"
    for idx, line in enumerate(lines):
        if line.strip() != step_header:
            continue
        step_indent = len(line) - len(line.lstrip())
        script_lines: list[str] = []
        run_indent: int | None = None
        for body_line in lines[idx + 1 :]:
            stripped = body_line.strip()
            indent = len(body_line) - len(body_line.lstrip())
            if run_indent is None:
                if stripped and indent <= step_indent:
                    break
                if stripped == "run: |":
                    run_indent = indent
                continue
            if stripped and indent <= run_indent:
                break
            script_lines.append(body_line if stripped else "")
        while script_lines and not script_lines[-1]:
            script_lines.pop()
        if run_indent is not None and script_lines:
            return textwrap.dedent("\n".join(script_lines)) + "\n"
        raise AssertionError(f"Workflow step {step_name!r} has no multiline run block")
    raise AssertionError(f"Workflow step {step_name!r} not found")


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

    def _run_git(self, cwd: Path, *args: str, env: dict[str, str] | None = None) -> str:
        result = subprocess.run(
            ["git", *args],
            cwd=cwd,
            env=env,
            capture_output=True,
            text=True,
        )
        if result.returncode != 0:
            raise AssertionError(
                f"git {' '.join(args)} failed ({result.returncode}): {result.stderr.strip()}"
            )
        return result.stdout.strip()

    def _prepare_workflow_fixture(self, tmp: Path, open_pr_number: str) -> tuple[Path, Path, Path, dict[str, str]]:
        bare = tmp / "origin.git"
        local = tmp / "local"
        bin_dir = tmp / "bin"
        bin_dir.mkdir()
        log_file = tmp / "gh.log"

        gh_script = bin_dir / "gh"
        gh_script.write_text(
            "#!/bin/sh\n"
            "set -eu\n"
            'if [ "${1:-}" = "pr" ] && [ "${2:-}" = "list" ]; then\n'
            '  printf "%s" "${FAKE_GH_OPEN_PR:-}"\n'
            "  exit 0\n"
            "fi\n"
            'printf "%s\\n" "$*" >> "${FAKE_GH_LOG}"\n',
            encoding="utf-8",
        )
        gh_script.chmod(0o755)

        env = os.environ.copy()
        env["PATH"] = f"{bin_dir}:{env['PATH']}"
        env["GIT_CONFIG_NOSYSTEM"] = "1"
        env["GIT_CONFIG_GLOBAL"] = "/dev/null"
        env["FAKE_GH_OPEN_PR"] = open_pr_number
        env["FAKE_GH_LOG"] = str(log_file)

        self._run_git(tmp, "init", "--bare", "-b", "main", str(bare), env=env)
        self._run_git(tmp, "clone", bare.as_uri(), str(local), env=env)
        self._run_git(local, "config", "user.name", "Test User", env=env)
        self._run_git(local, "config", "user.email", "test@example.com", env=env)
        self._run_git(local, "config", "core.hooksPath", "/dev/null", env=env)

        for filename in MODULE.README_FILES:
            (local / filename).write_text("old\n", encoding="utf-8")
        self._run_git(local, "add", *MODULE.README_FILES, env=env)
        self._run_git(local, "commit", "-m", "initial readmes", env=env)
        self._run_git(local, "push", "-u", "origin", "main", env=env)
        return bare, local, log_file, env

    def _run_push_workflow_step(self, local: Path, env: dict[str, str]) -> subprocess.CompletedProcess:
        script = extract_workflow_step_script(
            WORKFLOW_PATH.read_text(encoding="utf-8"),
            "Push branch and open pull request",
        )
        return subprocess.run(
            ["bash", "-euo", "pipefail", "-c", script],
            cwd=local,
            env=env,
            capture_output=True,
            text=True,
        )

    def test_fetch_github_pages_reports_gh_stderr_on_failure(self):
        failed = mock.Mock(returncode=1, stdout="", stderr="HTTP 403: API rate limit exceeded\n")
        with mock.patch.object(MODULE.subprocess, "run", return_value=failed):
            with self.assertRaises(RuntimeError) as raised:
                MODULE.fetch_github_pages("repos/example/repo/contributors")
        self.assertIn("API rate limit exceeded", str(raised.exception))
        self.assertIn("exit code 1", str(raised.exception))

    def test_workflow_skips_force_push_and_ci_when_open_pr_matches_refreshed_readmes(self):
        with tempfile.TemporaryDirectory() as tmp_dir:
            tmp = Path(tmp_dir)
            bare, local, log_file, env = self._prepare_workflow_fixture(tmp, open_pr_number="42")

            self._run_git(local, "checkout", "-b", "chore/update-contributors", env=env)
            for filename in MODULE.README_FILES:
                (local / filename).write_text("v1\n", encoding="utf-8")
            self._run_git(local, "commit", "-am", "v1 readmes", env=env)
            self._run_git(local, "push", "-u", "origin", "chore/update-contributors", env=env)
            initial_sha = self._run_git(bare, "rev-parse", "refs/heads/chore/update-contributors", env=env)

            self._run_git(local, "checkout", "main", env=env)
            self._run_git(local, "branch", "-D", "chore/update-contributors", env=env)
            for filename in MODULE.README_FILES:
                (local / filename).write_text("v1\n", encoding="utf-8")

            first_run = self._run_push_workflow_step(local, env)
            self.assertEqual(first_run.returncode, 0, first_run.stderr)
            self.assertEqual(
                self._run_git(bare, "rev-parse", "refs/heads/chore/update-contributors", env=env),
                initial_sha,
            )
            self.assertFalse(log_file.exists(), f"Expected no gh calls, got: {log_file.read_text() if log_file.exists() else ''}")

            (local / "README.md").write_text("v2\n", encoding="utf-8")
            second_run = self._run_push_workflow_step(local, env)
            self.assertEqual(second_run.returncode, 0, second_run.stderr)
            updated_sha = self._run_git(bare, "rev-parse", "refs/heads/chore/update-contributors", env=env)
            self.assertNotEqual(updated_sha, initial_sha)
            self.assertEqual(
                self._run_git(bare, "show", "refs/heads/chore/update-contributors:README.md", env=env),
                "v2",
            )
            gh_calls = log_file.read_text(encoding="utf-8")
            self.assertIn("workflow run quality.yml --ref chore/update-contributors", gh_calls)
            self.assertNotIn("pr create", gh_calls)

    def test_workflow_creates_pr_and_dispatches_ci_when_no_open_pr_exists(self):
        with tempfile.TemporaryDirectory() as tmp_dir:
            tmp = Path(tmp_dir)
            bare, local, log_file, env = self._prepare_workflow_fixture(tmp, open_pr_number="")

            for filename in MODULE.README_FILES:
                (local / filename).write_text("v1\n", encoding="utf-8")

            run = self._run_push_workflow_step(local, env)
            self.assertEqual(run.returncode, 0, run.stderr)
            self.assertEqual(
                self._run_git(bare, "show", "refs/heads/chore/update-contributors:README.md", env=env),
                "v1",
            )
            self.assertEqual(
                self._run_git(bare, "show", "refs/heads/chore/update-contributors:README.de.md", env=env),
                "v1",
            )
            gh_calls = log_file.read_text(encoding="utf-8")
            self.assertIn("pr create --base main --head chore/update-contributors", gh_calls)
            self.assertIn("workflow run quality.yml --ref chore/update-contributors", gh_calls)

    def test_german_readme_is_synced_by_script_and_workflow(self):
        self.assertIn("README.de.md", MODULE.README_FILES)
        workflow_text = WORKFLOW_PATH.read_text(encoding="utf-8")
        paths_section = workflow_text.split("paths:\n", 1)[1].split("push:\n", 1)[0]
        diff_line = next(line for line in workflow_text.splitlines() if "git diff --quiet -- " in line)
        diff_tokens = [token.rstrip(";") for token in diff_line.split()]
        readmes_array = workflow_text.split("readmes=(\n", 1)[1].split(")", 1)[0]
        for filename in MODULE.README_FILES:
            self.assertIn(f"- {filename}", paths_section)
            self.assertIn(filename, diff_tokens)
            self.assertIn(filename, readmes_array.split())

    def test_workflow_runs_unit_tests_and_guards_update_job_from_pull_requests(self):
        workflow_text = WORKFLOW_PATH.read_text(encoding="utf-8")
        self.assertIn("\n  pull_request:\n", workflow_text)
        self.assertIn("test_update_contributors.py", workflow_text)
        update_section = workflow_text.split("\n  update:\n", 1)[1]
        self.assertIn("if: github.event_name != 'pull_request'", update_section)
        self.assertIn("needs: test", update_section)


if __name__ == "__main__":
    unittest.main()
