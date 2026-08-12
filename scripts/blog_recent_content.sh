#!/usr/bin/env bash
# blog_recent_content.sh - show latest Hugo content activity
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/common.sh"

show_usage() {
  cat <<'EOF'
Usage: blog_recent_content.sh [limit]

Show the latest Hugo content files, sorted by front matter date when available.

Arguments:
  limit  Positive integer count of files to show. Defaults to 10.
EOF
}

case "${1:-}" in
  -h|--help|help)
    show_usage
    exit 0
    ;;
esac

if [ "$#" -gt 1 ]; then
  show_usage >&2
  exit "${EXIT_INVALID_ARGS:-2}"
fi

DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$SCRIPT_DIR/.." && pwd)}"
CONFIG_LIB="$DOTFILES_DIR/scripts/lib/config.sh"
if [ -f "$CONFIG_LIB" ]; then
  # shellcheck disable=SC1090
  source "$CONFIG_LIB"
else
  echo "Configuration library not found: $CONFIG_LIB" >&2
  exit 1
fi

CONTENT_DIR="${BLOG_CONTENT_DIR:-}"
if [ -z "$CONTENT_DIR" ]; then
  echo "BLOG_CONTENT_DIR is not set. Set it in dotfiles/.env (loaded by config.sh)." >&2
  exit 1
fi

if [ ! -d "$CONTENT_DIR" ]; then
  echo "Content directory not found: $CONTENT_DIR" >&2
  exit 1
fi

LIMIT=${1:-10}
if [[ ! "$LIMIT" =~ ^[0-9]+$ ]] || [ "$LIMIT" -lt 1 ]; then
  echo "Limit must be a positive integer: $LIMIT" >&2
  exit "${EXIT_INVALID_ARGS:-2}"
fi

BLOG_CONTENT_DIR="$CONTENT_DIR" LIMIT="$LIMIT" python3 <<'PY'
import os
from pathlib import Path
from datetime import datetime
import sys

content_dir = Path(os.environ.get("BLOG_CONTENT_DIR"))
limit = int(os.environ.get("LIMIT", "10"))

keys = ["last_updated", "lastUpdated", "datePublished", "date", "publishDate"]

def parse_front_matter(path: Path):
    try:
        text = path.read_text(encoding="utf-8")
    except Exception:
        return {}
    if not text.startswith("---"):
        return {}
    parts = text.split("---", 2)
    if len(parts) < 3:
        return {}
    front = parts[1].strip().splitlines()
    data = {}
    for line in front:
        if not line.strip() or line.strip().startswith(('#', '//')):
            continue
        if ':' not in line:
            continue
        key, value = line.split(':', 1)
        data[key.strip()] = value.strip().strip('"').strip("'")
    return data

def parse_date(raw):
    if not raw:
        return None
    raw = raw.strip()
    if raw.endswith('Z'):
        raw = raw[:-1] + '+00:00'
    for fmt in ("%Y-%m-%dT%H:%M:%S%z", "%Y-%m-%dT%H:%M:%S", "%Y-%m-%d"):
        try:
            dt = datetime.strptime(raw, fmt)
            # Remove timezone info for consistency
            return dt.replace(tzinfo=None) if dt.tzinfo else dt
        except ValueError:
            continue
    try:
        dt = datetime.fromisoformat(raw)
        # Remove timezone info for consistency
        return dt.replace(tzinfo=None) if dt.tzinfo else dt
    except Exception:
        return None

entries = []
for path in content_dir.rglob('*.md'):
    try:
        path.relative_to(content_dir)
    except ValueError:
        continue
    if path.parent == content_dir:
        continue
    if path.name == "_index.md":
        continue
    fm = parse_front_matter(path)
    dt = None
    for key in keys:
        if key in fm:
            dt = parse_date(fm[key])
            if dt:
                break
    if dt is None:
        dt = datetime.fromtimestamp(path.stat().st_mtime)
    entries.append((dt, path))

entries.sort(key=lambda item: item[0], reverse=True)
print(f"Showing {min(limit, len(entries))} latest files from {content_dir} (sorted by front matter date if available):")
for dt, path in entries[:limit]:
    print(f"{dt:%Y-%m-%d}  {path.relative_to(content_dir)}")
PY
