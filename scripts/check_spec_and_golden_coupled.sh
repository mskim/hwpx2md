#!/usr/bin/env bash
# Fails if a commit touches spec/hwpx-markdown-spec.md without
# touching test/golden/ (or vice versa). Runs against the PR's
# diff range.
set -euo pipefail

BASE_SHA="${1:-origin/main}"
HEAD_SHA="${2:-HEAD}"

changed=$(git diff --name-only "$BASE_SHA".."$HEAD_SHA")

touched_spec=false
touched_golden=false

while IFS= read -r f; do
  case "$f" in
    spec/hwpx-markdown-spec.md) touched_spec=true ;;
    test/golden/*)              touched_golden=true ;;
  esac
done <<< "$changed"

if $touched_spec && ! $touched_golden; then
  echo "ERROR: spec changed but no goldens updated." >&2
  exit 1
fi

if $touched_golden && ! $touched_spec; then
  echo "WARN: goldens changed but spec not updated — is this a bug fix?" >&2
  # Warning only, not a hard failure.
fi

echo "OK: spec/golden coupling check passed."
