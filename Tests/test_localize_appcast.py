import importlib.util
import json
import os
from pathlib import Path
import plistlib
import shlex
import shutil
import subprocess
import sys
import tempfile
import unittest
from xml.dom import minidom

SPEC = importlib.util.spec_from_file_location("localize_appcast", Path(__file__).resolve().parents[1] / "scripts/localize-appcast.py")
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class LocalizeAppcastTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.appcast = self.root / "appcast.xml"
        self.original = ('<?xml version="1.0"?><rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">'
                         '<channel><item><description>old</description><enclosure url="https://example.com/a.dmg" '
                         'sparkle:edSignature="signature" length="123"/></item></channel></rss>')
        self.appcast.write_text(self.original)
        self.plist = self.root / "Info.plist"
        self.plist.write_bytes(plistlib.dumps({}))
        for language in MODULE.LANGUAGES:
            (self.root / f"{language}.html").write_text(f"<p>{language} &amp; text</p>")

    def test_embeds_each_language_and_preserves_signed_enclosure(self):
        MODULE.localize(self.appcast, self.root, self.plist)
        document = minidom.parse(str(self.appcast))
        descriptions = document.getElementsByTagName("description")
        self.assertEqual([node.getAttribute("xml:lang") for node in descriptions], list(MODULE.LANGUAGES))
        self.assertEqual(descriptions[0].firstChild.data, "<p>en &amp; text</p>")
        enclosure = document.getElementsByTagName("enclosure")[0]
        self.assertEqual(enclosure.getAttribute("sparkle:edSignature"), "signature")
        self.assertEqual(enclosure.getAttribute("length"), "123")

    def test_missing_translation_leaves_feed_unchanged(self):
        (self.root / "ko.html").unlink()
        with self.assertRaises(FileNotFoundError):
            MODULE.localize(self.appcast, self.root, self.plist)
        self.assertEqual(self.appcast.read_text(), self.original)

    def test_includes_german_and_rejects_missing_de_translation(self):
        self.assertIn("de", MODULE.LANGUAGES)
        (self.root / "de.html").unlink()
        with self.assertRaises(FileNotFoundError):
            MODULE.localize(self.appcast, self.root, self.plist)
        self.assertEqual(self.appcast.read_text(), self.original)

    def assert_lists_arm64_first_and_stops_without_translation(self, command, arm64, env):
        # Exercise the release commands with a pre-generated fixture and no signing key.
        repo = Path(__file__).resolve().parents[1]
        for directory in ("App", "dist", "scripts"):
            (self.root / directory).mkdir()
        (self.root / "App/Info.plist").write_bytes(plistlib.dumps({"CFBundleShortVersionString": "1"}))
        for name, requirement in (
            ("FanBar-1", ""),
            (arm64, "<sparkle:hardwareRequirements>arm64</sparkle:hardwareRequirements>"),
        ):
            (self.root / f"dist/{name}.dmg").touch()
            (self.root / f"{name}.xml").write_text(self.original.replace("a.dmg", f"{name}.dmg").replace(
                "<item>", f"<item><sparkle:version>1</sparkle:version>{requirement}"))
        for name in ("localize-appcast.py", "add-arm64-update.py"):
            shutil.copy(repo / "scripts" / name, self.root / "scripts")
        generator = self.root / ".build/artifacts/sparkle/Sparkle/bin/generate_appcast"
        generator.parent.mkdir(parents=True)
        generator.write_text('#!/bin/sh\ncat >/dev/null\nfor directory; do :; done\n'
                             'cp "$(basename "$directory"/*.dmg .dmg).xml" "$directory/appcast.xml"\n')
        generator.chmod(0o755)
        notes = self.root / "docs/releases/v1"
        notes.mkdir(parents=True)
        for language in MODULE.LANGUAGES:
            shutil.copy(self.root / f"{language}.html", notes)
        run = {"cwd": self.root, "env": dict(os.environ, **env), "stdin": subprocess.DEVNULL, "capture_output": True}
        output = self.root / "dist/appcast.xml"
        subprocess.run(command, check=True, **run)
        items = minidom.parse(str(output)).getElementsByTagName("item")
        self.assertEqual([item.getElementsByTagName("enclosure")[0].getAttribute("url") for item in items],
                         [f"https://example.com/{arm64}.dmg", "https://example.com/FanBar-1.dmg"])
        for item in items:
            self.assertEqual([node.getAttribute("xml:lang") for node in item.getElementsByTagName("description")],
                             list(MODULE.LANGUAGES))

        output.unlink()
        (notes / "ko.html").unlink()
        result = subprocess.run(command, text=True, **run)
        self.assertIn("ko.html", result.stderr)
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(output.exists())

    @unittest.skipUnless(sys.platform == "darwin", "The macOS release workflow uses PlistBuddy")
    def test_ci_release_step_generates_feed(self):
        workflow = Path(__file__).resolve().parents[1] / ".github/workflows/macos-release.yml"
        step = json.loads(subprocess.check_output([
            "ruby", "-ryaml", "-rjson", "-e",
            'steps = YAML.load_file(ARGV[0]).fetch("jobs").fetch("release").fetch("steps"); '
            'puts JSON.generate(steps.find { |s| s["name"] == "Generate signed Sparkle appcast" })',
            str(workflow),
        ]))
        (self.root / "generate.zsh").write_text(step["run"])
        self.assert_lists_arm64_first_and_stops_without_translation(
            shlex.split(step.get("shell", "zsh {0}").replace("{0}", "generate.zsh")), "FanBar-v1-arm64",
            {"RUNNER_TEMP": str(self.root), "GITHUB_REF_NAME": "v1", "GITHUB_REPOSITORY": "example/repo",
             "SPARKLE_PRIVATE_KEY": ""})

    @unittest.skipUnless(sys.platform == "darwin", "The local release script uses ditto")
    def test_local_release_script_generates_feed(self):
        # The whole script signs and publishes, so run only its feed generation.
        script = (Path(__file__).resolve().parents[1] / "scripts/release-local.sh").read_text()
        start = script.index('updates_root="$(mktemp -d)"')
        (self.root / "generate.zsh").write_text(script[start:script.index("if ! git rev-parse", start)])
        self.assert_lists_arm64_first_and_stops_without_translation(
            ["zsh", "-euo", "pipefail", "generate.zsh"], "FanBar-1-arm64",
            {"project_root": str(self.root), "version": "1", "tag": "v1", "repository": "example/repo",
             "sparkle_account": "test", "dmg_path": str(self.root / "dist/FanBar-1.dmg"),
             "arm64_dmg": str(self.root / "dist/FanBar-1-arm64.dmg"),
             "generate_appcast": str(self.root / ".build/artifacts/sparkle/Sparkle/bin/generate_appcast")})

    def test_signed_feeds_are_not_modified(self):
        self.plist.write_bytes(plistlib.dumps({"SURequireSignedFeed": True}))
        with self.assertRaises(ValueError):
            MODULE.localize(self.appcast, self.root, self.plist)
        self.assertEqual(self.appcast.read_text(), self.original)

    def test_multiple_items_are_rejected(self):
        self.appcast.write_text(self.original.replace('</channel>', '<item/></channel>'))
        with self.assertRaises(ValueError):
            MODULE.localize(self.appcast, self.root, self.plist)


if __name__ == "__main__":
    unittest.main()
