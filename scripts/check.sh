#!/usr/bin/env bash
# wempe-kit check and release (JOE-538).
#
#   scripts/check.sh               regenerate check, Python tests, Swift tests (iOS), tvOS + macOS builds
#   scripts/check.sh --tag 0.2.0   all of the above on a clean tree, then an annotated tag, pushed to origin
#
# Apps pin an exact tag (SwiftPM `exactVersion`), so every change they should get
# needs a new tag. Tags are semver without a "v" (0.1.0, 0.2.0).
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT=$(pwd)
TAG=""
if [[ "${1:-}" == "--tag" ]]; then
  TAG="${2:?usage: scripts/check.sh --tag <semver>}"
  [[ "$TAG" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "tag must be semver like 0.2.0" >&2; exit 2; }
elif [[ $# -gt 0 ]]; then
  echo "usage: scripts/check.sh [--tag <semver>]" >&2; exit 2
fi

# One Simulator / xcodebuild job at a time on the Mac mini (pipeline lock), when present.
LOCK=()
if [[ -x "$HOME/AI/t3-grokbot-pipeline/bin/sim-lock" ]]; then
  LOCK=("$HOME/AI/t3-grokbot-pipeline/bin/sim-lock" run --)
fi
DEST="${WEMPEKIT_TEST_DESTINATION:-platform=iOS Simulator,name=iPhone 17}"
DD="${TMPDIR:-/tmp}/WempeKitDerivedData"

if [[ -n "$TAG" ]]; then
  [[ -z "$(git status --porcelain)" ]] || { echo "working tree not clean" >&2; exit 1; }
  git rev-parse -q --verify "refs/tags/$TAG" >/dev/null && { echo "tag $TAG exists" >&2; exit 1; }
fi

echo "== tokens: generated files current"
python3 -I scripts/gen_tokens.py --check

echo "== tokens: generator tests"
uv run --quiet --with pytest pytest -q scripts/tests

echo "== Swift tests (iOS Simulator)"
"${LOCK[@]}" xcodebuild -scheme WempeKit -destination "$DEST" -derivedDataPath "$DD" -quiet test

echo "== tvOS and macOS builds"
"${LOCK[@]}" xcodebuild -scheme WempeKit -destination 'generic/platform=tvOS Simulator' -derivedDataPath "$DD" -quiet build
"${LOCK[@]}" xcodebuild -scheme WempeKit -destination 'generic/platform=macOS' -derivedDataPath "$DD" -quiet build

if [[ -n "$TAG" ]]; then
  [[ -z "$(git status --porcelain)" ]] || { echo "checks changed the tree; commit or clean first" >&2; exit 1; }
  git tag -a "$TAG" -m "wempe-kit $TAG"
  git push origin "refs/tags/$TAG"
  echo "tagged and pushed $TAG at $(git rev-parse --short HEAD)"
else
  echo "all checks passed ($ROOT)"
fi
