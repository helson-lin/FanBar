import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from xml.dom import minidom

SPEC = importlib.util.spec_from_file_location("add_arm64_update", Path(__file__).resolve().parents[1] / "scripts/add-arm64-update.py")
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


def feed(name, version="48", requirements=""):
    return ('<?xml version="1.0"?><rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">'
            f'<channel><title>FanBar</title><item><sparkle:version>{version}</sparkle:version>{requirements}'
            f'<enclosure url="https://example.com/{name}.dmg" sparkle:edSignature="{name}"/></item></channel></rss>')


ARM64 = "<sparkle:hardwareRequirements>arm64</sparkle:hardwareRequirements>"


class AddArm64UpdateTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.appcast = Path(temp.name) / "universal.xml"
        self.arm64 = Path(temp.name) / "arm64.xml"
        self.appcast.write_text(feed("universal"))
        self.arm64.write_text(feed("arm64", requirements=ARM64))

    def assert_rejected(self):
        original = self.appcast.read_text()
        with self.assertRaises(ValueError):
            MODULE.add_arm64_update(self.appcast, self.arm64)
        self.assertEqual(self.appcast.read_text(), original)

    def test_arm64_update_precedes_universal_and_only_it_requires_arm64(self):
        MODULE.add_arm64_update(self.appcast, self.arm64)
        items = minidom.parse(str(self.appcast)).getElementsByTagName("item")
        self.assertEqual([item.getElementsByTagName("enclosure")[0].getAttribute("sparkle:edSignature")
                          for item in items], ["arm64", "universal"])
        self.assertEqual([len(item.getElementsByTagName("sparkle:hardwareRequirements")) for item in items], [1, 0])

    def test_arm64_update_without_hardware_requirement_is_rejected(self):
        self.arm64.write_text(feed("arm64"))
        self.assert_rejected()

    def test_fallback_that_requires_arm64_is_rejected(self):
        self.appcast.write_text(feed("universal", requirements=ARM64))
        self.assert_rejected()

    def test_different_versions_are_rejected(self):
        self.arm64.write_text(feed("arm64", version="47", requirements=ARM64))
        self.assert_rejected()

    def test_blank_versions_are_rejected(self):
        self.appcast.write_text(feed("universal", version=" "))
        self.arm64.write_text(feed("arm64", version=" ", requirements=ARM64))
        self.assert_rejected()

    def test_feed_that_already_has_two_updates_is_rejected(self):
        MODULE.add_arm64_update(self.appcast, self.arm64)
        self.assert_rejected()

    def test_feed_with_two_universal_updates_is_rejected(self):
        self.appcast.write_text(feed("universal").replace(
            "</channel>", "<item><sparkle:version>47</sparkle:version></item></channel>"))
        self.assert_rejected()

    def test_rejection_exits_nonzero_so_the_release_stops(self):
        self.arm64.write_text(feed("arm64"))
        result = subprocess.run([sys.executable, MODULE.__file__, self.appcast, self.arm64],
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 1)
        self.assertIn("must require arm64 hardware", result.stderr)


if __name__ == "__main__":
    unittest.main()
