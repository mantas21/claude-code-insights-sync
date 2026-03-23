#!/usr/bin/env bash
set -euo pipefail

export PATH="/usr/local/bin:/usr/bin:/bin:/opt/homebrew/bin:$HOME/.local/bin"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

# Source environment variables
if [[ -f "$SCRIPT_DIR/../.env" ]]; then
  # shellcheck disable=SC1091
  source "$SCRIPT_DIR/../.env"
else
  log "ERROR: .env file not found at $SCRIPT_DIR/../.env"
  exit 1
fi

if [[ -z "${GITHUB_TOKEN:-}" ]]; then
  log "ERROR: GITHUB_TOKEN not set in .env"
  exit 1
fi

if [[ -z "${MACHINE_NAME:-}" ]]; then
  log "ERROR: MACHINE_NAME not set in .env"
  exit 1
fi

if [[ -z "${GITHUB_REPO:-}" ]]; then
  log "ERROR: GITHUB_REPO not set in .env"
  exit 1
fi

cd "$REPO_DIR"

# Set remote URL for non-interactive auth
git remote set-url origin "https://${GITHUB_TOKEN}@github.com/${GITHUB_REPO}.git"

log "Pulling latest changes..."
git pull --rebase --quiet

FACETS_DIR="$HOME/.claude/usage-data/facets"
SESSION_META_DIR="$HOME/.claude/usage-data/session-meta"

if [[ ! -d "$FACETS_DIR" ]]; then
  log "No facets directory found at $FACETS_DIR, nothing to do."
  exit 0
fi

copied=0

for facet_file in "$FACETS_DIR"/*.json; do
  [[ -f "$facet_file" ]] || continue

  uuid="$(basename "$facet_file" .json)"
  meta_file="$SESSION_META_DIR/${uuid}.json"

  # Determine ISO week from session-meta start_time, fall back to current week
  if [[ -f "$meta_file" ]]; then
    week=$(/usr/bin/env python3 -c "
import json, datetime, sys
try:
    with open('$meta_file') as f:
        data = json.load(f)
    ts = data['start_time']
    if isinstance(ts, (int, float)):
        if ts > 1e12:
            ts = ts / 1000
        dt = datetime.datetime.fromtimestamp(ts, tz=datetime.timezone.utc)
    else:
        dt = datetime.datetime.fromisoformat(str(ts).replace('Z', '+00:00'))
    iso = dt.isocalendar()
    print(f'{iso[0]}-W{iso[1]:02d}')
except Exception as e:
    print('', file=sys.stderr)
    sys.exit(1)
" 2>/dev/null) || week=""
  else
    week=""
  fi

  if [[ -z "$week" ]]; then
    week="$(date -u +%G-W%V)"
  fi

  dest_facets="$REPO_DIR/$week/$MACHINE_NAME/facets"
  dest_meta="$REPO_DIR/$week/$MACHINE_NAME/session-meta"
  mkdir -p "$dest_facets" "$dest_meta"

  cp -n "$facet_file" "$dest_facets/" 2>/dev/null && ((copied++)) || true

  if [[ -f "$meta_file" ]]; then
    cp -n "$meta_file" "$dest_meta/" 2>/dev/null || true
  fi
done

log "Copied $copied new facet file(s) for $MACHINE_NAME."

git add -A
if ! git diff --cached --quiet; then
  git commit -m "facets: $MACHINE_NAME $(date +%Y-%m-%d)"
  log "Pushing changes..."
  git push
  log "Push complete."
else
  log "No new changes to commit."
fi

# Sync shared CLAUDE.md context from repo if newer
REPO_CLAUDE_MD="$REPO_DIR/context/CLAUDE.md"
LOCAL_CLAUDE_MD="$HOME/.claude/CLAUDE.md"

if [[ -f "$REPO_CLAUDE_MD" ]]; then
  if [[ ! -f "$LOCAL_CLAUDE_MD" ]] || [[ "$REPO_CLAUDE_MD" -nt "$LOCAL_CLAUDE_MD" ]]; then
    cp "$REPO_CLAUDE_MD" "$LOCAL_CLAUDE_MD"
    log "Updated local CLAUDE.md from repo context."
  fi
fi

log "Done."
