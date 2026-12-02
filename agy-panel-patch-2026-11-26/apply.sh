#!/usr/bin/env bash
set -euo pipefail

if [[ $(id -u) -ne 0 ]]; then
  echo "apply.sh must be run as root (e.g. via sudo -A)." >&2
  exit 1
fi

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET="/usr/bin/omarchy-agent-usage-agy"
PATCHED="$DIR/omarchy-agent-usage-agy.patched"
TS="$(date +%Y%m%d-%H%M%S)"
BACKUP="$DIR/omarchy-agent-usage-agy.backup-$TS"

if [[ ! -f "$TARGET" ]]; then
  echo "Target not found: $TARGET" >&2
  exit 1
fi

if [[ ! -f "$PATCHED" ]]; then
  echo "Patched file not found: $PATCHED" >&2
  exit 1
fi

# Timestamped backup of the live file before modifying it.
cp -p "$TARGET" "$BACKUP"
chown cyberoak:cyberoak "$BACKUP"
echo "BACKUP_PATH=$BACKUP"

# Install patched script with identical ownership (root:root) and mode (0755).
OWNER="$(stat -c '%u:%g' "$TARGET")"
MODE="$(stat -c '%a' "$TARGET")"
TMP="$(mktemp "${TARGET}.XXXXXX")"
trap 'rm -f "$TMP"' EXIT
cp "$PATCHED" "$TMP"
chown "$OWNER" "$TMP"
chmod "$MODE" "$TMP"
mv -f "$TMP" "$TARGET"
trap - EXIT

echo "APPLIED=$TARGET ($(stat -c '%U:%G %a %s' "$TARGET"))"
