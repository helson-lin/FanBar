#!/usr/bin/env bash
# Installs the SwiftFormat and SwiftLint versions pinned in scripts/lint-tools.env
# into .build/lint-tools/bin, verifying each download's sha256. The pre-commit
# hook prefers that directory over PATH; CI adds it to PATH.
set -euo pipefail
cd -P "$(git rev-parse --show-toplevel)"
. ./scripts/lint-tools.env

bin=.build/lint-tools/bin
mkdir -p "$bin"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

verify_sha256() {
  local expected=$1 file=$2
  if command -v sha256sum >/dev/null 2>&1; then
    printf '%s  %s\n' "$expected" "$file" | sha256sum -c --status -
  else
    printf '%s  %s\n' "$expected" "$file" | shasum -a 256 -c --quiet -
  fi
}

fetch() {
  local name=$1 url=$2 sha=$3 inner=$4
  curl -fsSL --retry 3 -o "$work/$name.zip" "$url"
  verify_sha256 "$sha" "$work/$name.zip" \
    || { printf 'install-lint-tools: %s checksum mismatch\n' "$name" >&2; exit 1; }
  unzip -oq "$work/$name.zip" -d "$work/$name"
  install -m 755 "$work/$name/$inner" "$bin/$name"
}

platform="$(uname -s):$(uname -m)"
case "$platform" in
  Darwin:*)
    swiftformat_asset=swiftformat.zip
    swiftformat_inner=swiftformat
    swiftformat_sha="$SWIFTFORMAT_SHA256"
    swiftlint_asset=portable_swiftlint.zip
    swiftlint_inner=swiftlint
    swiftlint_sha="$SWIFTLINT_SHA256"
    ;;
  Linux:x86_64|Linux:amd64)
    swiftformat_asset=swiftformat_linux.zip
    swiftformat_inner=swiftformat_linux
    swiftformat_sha="$SWIFTFORMAT_LINUX_AMD64_SHA256"
    # Use the dynamic binary (not swiftlint-static, which disables SourceKit
    # rules such as statement_position and vertical_whitespace_closing_braces).
    swiftlint_asset=swiftlint_linux_amd64.zip
    swiftlint_inner=swiftlint
    swiftlint_sha="$SWIFTLINT_LINUX_AMD64_SHA256"
    ;;
  Linux:aarch64|Linux:arm64)
    swiftformat_asset=swiftformat_linux_aarch64.zip
    swiftformat_inner=swiftformat_linux_aarch64
    swiftformat_sha="$SWIFTFORMAT_LINUX_ARM64_SHA256"
    swiftlint_asset=swiftlint_linux_arm64.zip
    swiftlint_inner=swiftlint
    swiftlint_sha="$SWIFTLINT_LINUX_ARM64_SHA256"
    ;;
  *)
    printf 'install-lint-tools: unsupported platform %s\n' "$platform" >&2
    exit 1
    ;;
esac

fetch swiftformat \
  "https://github.com/nicklockwood/SwiftFormat/releases/download/$SWIFTFORMAT_VERSION/$swiftformat_asset" \
  "$swiftformat_sha" \
  "$swiftformat_inner"

fetch swiftlint \
  "https://github.com/realm/SwiftLint/releases/download/$SWIFTLINT_VERSION/$swiftlint_asset" \
  "$swiftlint_sha" \
  "$swiftlint_inner"

swiftformat_installed="$("$bin/swiftformat" --version)"
swiftlint_installed="$("$bin/swiftlint" version)"
printf 'Installed swiftformat %s and swiftlint %s in %s.\n' \
  "$swiftformat_installed" \
  "$swiftlint_installed" \
  "$bin"
