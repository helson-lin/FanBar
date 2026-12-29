import json
from pathlib import Path
import subprocess
import tempfile
import unittest

REPO_ROOT = Path(__file__).resolve().parents[1]
SCRIPT = REPO_ROOT / "scripts/ci-packaging-relevant.sh"
WORKFLOW = REPO_ROOT / ".github/workflows/macos-release.yml"


class CIPackagingRelevantTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.repo = Path(self.temp.name)
        self._git("init", "-b", "main")
        self._git("config", "user.name", "Test")
        self._git("config", "user.email", "test@example.com")
        self._write("README.md", "init\n")
        self._git("add", ".")
        self._git("commit", "-m", "initial")
        self.base = self._git("rev-parse", "HEAD").stdout.strip()

    def _git(self, *args: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            ["git", *args],
            cwd=self.repo,
            capture_output=True,
            text=True,
            check=True,
        )

    def _write(self, rel: str, content: str = "change\n") -> None:
        path = self.repo / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")

    def _commit_changes(self, files: list[str]) -> str:
        self._git("checkout", "-B", "feature", self.base)
        for rel in files:
            self._write(rel)
        self._git("add", ".")
        self._git("commit", "-m", f"touch {', '.join(files)}")
        return self._git("rev-parse", "HEAD").stdout.strip()

    def _classify(self, event: str, base: str = "", head: str = "", is_draft: str = "false") -> str:
        args = ["bash", str(SCRIPT), event]
        if base or head or is_draft != "false":
            args.extend([base, head, is_draft])
        result = subprocess.run(
            args,
            cwd=self.repo,
            capture_output=True,
            text=True,
            check=True,
        )
        return result.stdout.strip()

    def test_non_pr_events_always_build(self):
        for event in ("push", "workflow_dispatch"):
            with self.subTest(event=event):
                self.assertEqual(self._classify(event), "package=true")

    def test_draft_pr_skips_even_for_packaging_changes(self):
        head = self._commit_changes(["scripts/package-app.sh"])
        self.assertEqual(self._classify("pull_request", self.base, head, "true"), "package=false")

    def test_ready_pr_without_packaging_changes_skips(self):
        head = self._commit_changes([
            "Sources/FanBar/FanMenu.swift",
            "Tests/FanBarTests/ExampleTests.swift",
            "README.md",
        ])
        self.assertEqual(self._classify("pull_request", self.base, head, "false"), "package=false")

    def test_ready_pr_with_each_packaging_path_builds(self):
        paths = [
            "Package.swift",
            "Package.resolved",
            "App/Info.plist",
            "WidgetExtension/project.yml",
            "Sources/FanBarWidget/Widget.swift",
            "Sources/FanBarShared/Model.swift",
            "Sources/FanBarUI/View.swift",
            "Sources/FanBar/Resources/data.json",
            "Sources/AppleSMC/smc.c",
            "Assets/DMG/bg.tiff",
            "integrations/raycast/cmd.sh",
            "scripts/package-app.sh",
            "scripts/build-dmg.sh",
            "scripts/notarize-dmg.sh",
            "scripts/release-local.sh",
            "scripts/export-diagnostics.command",
            "scripts/ci-packaging-relevant.sh",
            "scripts/localize-appcast.py",
            "scripts/add-arm64-update.py",
            "Tests/test_localize_appcast.py",
            "Tests/test_add_arm64_update.py",
            "Tests/test_packaging_scripts.py",
            "THIRD_PARTY_NOTICES.md",
            "ThirdParty/Sparkle-LICENSE.txt",
            ".github/workflows/macos-release.yml",
        ]
        for rel in paths:
            with self.subTest(path=rel):
                head = self._commit_changes([rel])
                self.assertEqual(self._classify("pull_request", self.base, head, "false"), "package=true")

    def test_ready_pr_fails_when_base_or_head_missing(self):
        result = subprocess.run(
            ["bash", str(SCRIPT), "pull_request", "", "", "false"],
            cwd=self.repo,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("package=false", result.stdout)

    def test_ready_pr_fails_when_git_diff_errors(self):
        result = subprocess.run(
            ["bash", str(SCRIPT), "pull_request", "deadbeef0000", "deadbeef1111", "false"],
            cwd=self.repo,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("package=false", result.stdout)

    def test_macos_release_workflow_wiring(self):
        raw = subprocess.check_output(
            ["ruby", "-ryaml", "-rjson", "-e", "puts JSON.generate(YAML.load_file(ARGV[0]))", str(WORKFLOW)],
            text=True,
        )
        data = json.loads(raw)
        on_section = data.get("on") or data.get("true")
        self.assertIsInstance(on_section, dict)
        self.assertEqual(
            set(on_section["pull_request"]["types"]),
            {"opened", "synchronize", "reopened", "ready_for_review"},
        )

        jobs = data["jobs"]
        self.assertEqual(
            jobs["changes"]["if"],
            "github.event_name != 'pull_request' || !github.event.pull_request.draft",
        )
        self.assertEqual(jobs["build"]["if"], "needs.changes.outputs.package == 'true'")

        build_steps = {step["name"]: step for step in jobs["build"]["steps"]}
        self.assertIn("Show toolchain", build_steps)
        self.assertEqual(build_steps["Show toolchain"]["id"], "toolchain")
        self.assertIn("Test Sparkle appcast generation", build_steps)
        self.assertIn("Cache SwiftPM", build_steps)
        cache_with = build_steps["Cache SwiftPM"]["with"]
        self.assertIn("!.build/widget-xcode", cache_with["path"])
        self.assertIn("steps.toolchain.outputs.cache-id", cache_with["key"])
        self.assertIn("steps.toolchain.outputs.cache-id", cache_with["restore-keys"])
        self.assertEqual(build_steps["Install DMG tooling"]["env"]["HOMEBREW_NO_AUTO_UPDATE"], "1")

        release_steps = {step["name"]: step for step in jobs["release"]["steps"]}
        self.assertNotIn("Cache SwiftPM", release_steps)
        self.assertEqual(release_steps["Install DMG tooling"]["env"]["HOMEBREW_NO_AUTO_UPDATE"], "1")


if __name__ == "__main__":
    unittest.main()
