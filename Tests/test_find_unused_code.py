from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

REPO_ROOT = Path(__file__).resolve().parents[1]
SCRIPT = REPO_ROOT / "scripts/find-unused-code.py"


class FindUnusedCodeTests(unittest.TestCase):
    def run_scan(self, root: Path) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [sys.executable, str(SCRIPT), str(root)],
            capture_output=True,
            text=True,
            check=False,
        )

    def make_repo(self, files: dict[str, str], allowlist: str = "") -> Path:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        for rel, content in files.items():
            path = root / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding="utf-8")
        allowlist_path = root / "scripts/unused-code-allowlist.txt"
        allowlist_path.parent.mkdir(parents=True, exist_ok=True)
        allowlist_path.write_text(allowlist, encoding="utf-8")
        return root

    def test_reports_unused_declaration_with_location(self):
        root = self.make_repo({
            "Sources/App/Orphan.swift": "struct UnusedThing {}\n",
        })
        result = self.run_scan(root)
        self.assertEqual(result.returncode, 1)
        self.assertIn("Sources/App/Orphan.swift:1: struct UnusedThing", result.stderr)

    def test_accepts_declaration_referenced_elsewhere_or_multiple_times(self):
        root = self.make_repo({
            "Sources/App/Def.swift": (
                "func crossFileHelper() {}\n"
                "let repeatedValue = 1\n"
                "func useRepeated() -> Int { repeatedValue }\n"
            ),
            "Sources/App/Use.swift": "func call() { crossFileHelper() }\n",
            "Sources/App/Entry.swift": "let _ = (call(), useRepeated())\n",
        })
        result = self.run_scan(root)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("No unused code found in Sources.", result.stdout)

    def test_ignores_references_only_in_line_comments(self):
        root = self.make_repo({
            "Sources/App/Commented.swift": (
                "func commentedOnly() {}\n"
                "// commentedOnly()\n"
            ),
        })
        result = self.run_scan(root)
        self.assertEqual(result.returncode, 1)
        self.assertIn("Sources/App/Commented.swift:1: func commentedOnly", result.stderr)

    def test_preserves_ascii_and_unicode_word_boundaries(self):
        root = self.make_repo({
            "Sources/App/Boundaries.swift": (
                "func helperName() {}\n"
                "let wrapper = \"helperNameExtra 风扇helperName\"\n"
                "let _ = wrapper\n"
            ),
        })
        result = self.run_scan(root)
        self.assertEqual(result.returncode, 1)
        self.assertIn("Sources/App/Boundaries.swift:1: func helperName", result.stderr)
        self.assertNotIn("wrapper", result.stderr)

    def test_ignores_allowlist_protocol_members_short_names_and_overrides(self):
        root = self.make_repo(
            {
                "Sources/App/Allowed.swift": (
                    "func allowedEntry() {}\n"
                    "var body: Int { 0 }\n"
                    "let xy = 1\n"
                    "override func overridden() {}\n"
                    "@objc func objcEntry() {}\n"
                    "@IBAction func actionEntry() {}\n"
                ),
            },
            allowlist="# framework hook\nallowedEntry # called dynamically\n",
        )
        result = self.run_scan(root)
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_repository_root_passes(self):
        result = self.run_scan(REPO_ROOT)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("No unused code found in Sources.", result.stdout)


if __name__ == "__main__":
    unittest.main()
