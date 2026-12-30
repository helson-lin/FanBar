#!/usr/bin/env bash
# Prints "package=true|false" for $GITHUB_OUTPUT: whether an event needs the
# universal DMG build in macos-release.yml. Non-PR events (main pushes, release
# tags, manual dispatches) always build; Draft PRs skip until ready for review;
# ready PRs build only when they touch packaging, signing, widget (including
# Sources/FanBarShared/ and Sources/FanBarUI/), AppleSMC, bundled resources,
# Sparkle appcast scripts/tests, or the release workflow.
# Usage: ci-packaging-relevant.sh <event> [base-sha] [head-sha] [is-draft]
set -euo pipefail
event=${1:?event}; base=${2:-}; head=${3:-}; is_draft=${4:-false}

if [[ "$event" != "pull_request" ]]; then
  echo "package=true"
  exit 0
fi

if [[ "$is_draft" == "true" ]]; then
  echo "Draft pull request; skipping universal DMG build until ready for review." >&2
  echo "package=false"
  exit 0
fi

if [[ -z "$base" || -z "$head" ]]; then
  echo "error: base and head SHAs are required for pull_request events." >&2
  exit 1
fi

packaging_pattern='^(Package\.(swift|resolved)|App/|WidgetExtension/|Sources/FanBarWidget/|Sources/FanBarShared/|Sources/FanBarUI/|Sources/FanBar/Resources/|Sources/AppleSMC/|Assets/|integrations/raycast/|scripts/(package-app|build-dmg|notarize-dmg|release-local|ci-packaging-relevant)\.sh$|scripts/export-diagnostics\.command$|scripts/(localize-appcast|add-arm64-update)\.py$|Tests/test_(localize_appcast|add_arm64_update|packaging_scripts)\.py$|THIRD_PARTY_NOTICES\.md$|ThirdParty/|\.github/workflows/macos-release\.yml$)'
changed=$(git diff --name-only "$base...$head")
relevant=$(printf '%s\n' "$changed" | grep -E "$packaging_pattern" || true)
if [[ -n "$relevant" ]]; then
  { echo "Packaging-relevant changes:"; echo "$relevant"; } >&2
  echo "package=true"
else
  echo "No packaging, widget, resource, or release-workflow changes; skipping universal DMG build." >&2
  echo "package=false"
fi
