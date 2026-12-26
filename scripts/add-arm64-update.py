#!/usr/bin/env python3
"""Offer the arm64 build ahead of the universal one in a generated appcast.

Sparkle installs the first item among equal versions, and Intel Macs skip an item
that requires arm64, so they fall through to the universal build.
"""
import argparse
from pathlib import Path
import sys
from xml.dom import minidom
from xml.parsers.expat import ExpatError


def text(item, tag: str) -> list[str]:
    return [node.firstChild.data.strip() for node in item.getElementsByTagName(tag) if node.firstChild]


def add_arm64_update(appcast: Path, arm64_appcast: Path) -> None:
    document = minidom.parse(str(appcast))
    items = document.getElementsByTagName("item")
    arm64_items = minidom.parse(str(arm64_appcast)).getElementsByTagName("item")
    if len(items) != 1 or len(arm64_items) != 1:
        raise ValueError("Expected exactly one update in each appcast")
    universal, arm64 = items[0], arm64_items[0]
    # Without this element Intel Macs would install a build they cannot launch.
    if text(arm64, "sparkle:hardwareRequirements") != ["arm64"]:
        raise ValueError("The arm64 update must require arm64 hardware")
    if text(universal, "sparkle:hardwareRequirements"):
        raise ValueError("The universal update must not have hardware requirements")
    versions = text(universal, "sparkle:version")
    if not any(versions) or versions != text(arm64, "sparkle:version"):
        raise ValueError("Both updates must have the same version")
    universal.parentNode.insertBefore(document.importNode(arm64, True), universal)
    appcast.write_bytes(document.toxml(encoding="utf-8"))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("appcast", type=Path)
    parser.add_argument("arm64_appcast", type=Path)
    args = parser.parse_args()
    try:
        add_arm64_update(args.appcast, args.arm64_appcast)
    except (OSError, ValueError, ExpatError) as error:
        print(f"Cannot add the arm64 update: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
