#!/usr/bin/env bash
set -euo pipefail

export PATH="/usr/local/bin:/usr/bin:/bin:/opt/homebrew/bin:$HOME/.local/bin"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

# Source environment variables
if [[ -f "$SCRIPT_DIR/../.env" ]]; then
  # shellcheck disable=SC1091
  source "$SCRIPT_DIR/../.env"
else
  echo "ERROR: .env file not found at $SCRIPT_DIR/../.env"
  exit 1
fi

if [[ -z "${GITHUB_TOKEN:-}" ]]; then
  echo "ERROR: GITHUB_TOKEN not set in .env"
  exit 1
fi

if [[ -z "${GITHUB_REPO:-}" ]]; then
  echo "ERROR: GITHUB_REPO not set in .env"
  exit 1
fi

cd "$REPO_DIR"

# Set remote URL for non-interactive auth
git remote set-url origin "https://${GITHUB_TOKEN}@github.com/${GITHUB_REPO}.git"

echo "Pulling latest data from all machines..."
git pull

LOCAL_FACETS="$HOME/.claude/usage-data/facets"
LOCAL_META="$HOME/.claude/usage-data/session-meta"
mkdir -p "$LOCAL_FACETS" "$LOCAL_META"

facets_copied=0
meta_copied=0

# Copy all facets from repo into local usage-data
for f in "$REPO_DIR"/*/*/facets/*.json; do
  [[ -f "$f" ]] || continue
  if cp -n "$f" "$LOCAL_FACETS/" 2>/dev/null; then
    ((facets_copied++))
  fi
done

# Copy all session-meta from repo into local usage-data
for f in "$REPO_DIR"/*/*/session-meta/*.json; do
  [[ -f "$f" ]] || continue
  if cp -n "$f" "$LOCAL_META/" 2>/dev/null; then
    ((meta_copied++))
  fi
done

echo ""
echo "=== Sync Summary ==="
echo "Facet files copied:        $facets_copied"
echo "Session-meta files copied: $meta_copied"
echo ""
echo "Data merged. Run /insights in Claude Code to generate combined report."
