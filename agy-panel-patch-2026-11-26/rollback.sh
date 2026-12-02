#!/usr/bin/env bash
set -euo pipefail

if [[ $(id -u) -ne 0 ]]; then
  echo "rollback.sh must be run as root (e.g. via sudo -A)." >&2
  exit 1
fi

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET="/usr/bin/omarchy-agent-usage-agy"
BACKUP="${1:-$DIR/omarchy-agent-usage-agy.orig}"

if [[ ! -f "$BACKUP" ]]; then
  echo "Backup file not found: $BACKUP" >&2
  exit 1
fi

OWNER="$(stat -c '%u:%g' "$TARGET")"
MODE="$(stat -c '%a' "$TARGET")"
TMP="$(mktemp "${TARGET}.XXXXXX")"
trap 'rm -f "$TMP"' EXIT
cp "$BACKUP" "$TMP"
chown "$OWNER" "$TMP"
chmod "$MODE" "$TMP"
mv -f "$TMP" "$TARGET"
trap - EXIT

echo "ROLLED_BACK=$TARGET from $BACKUP ($(stat -c '%U:%G %a %s' "$TARGET"))"
