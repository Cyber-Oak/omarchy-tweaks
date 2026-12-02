# Antigravity (`agy`) Panel Usage Collector Patch — 2026-11-26 / 2026-12-01

## What was wrong (2026-11-26)
In stock `omarchy 4.5.0-3` (`/usr/bin/omarchy-agent-usage-agy`, symlinked from `/usr/share/omarchy/bin/omarchy-agent-usage-agy`), `extract_limits()` searched the `v1internal:retrieveUserQuotaSummary` response's `groups` for a group containing `"gemini"` in `displayName` and silently fell back to `groups[0]` when none existed.

For this AICode-routed Google AI Pro account (`cloudaicompanionProject: "aicode-consumers"`), Google's `v1internal:retrieveUserQuotaSummary` returns only `"Claude and GPT models"` (`3p-5h` and `3p-weekly`, both untouched at `remainingFraction: 1` with no `resetTime`), omitting any Gemini group. The fallback mislabeled those unused 3P buckets as the plan's primary `Session (5-hour)` and `Weekly (7-day)` meters (`0.0%`, `resetsAt: ""`).

## What changed
### 2026-11-26 (Session-only fix)
1. **`extract_limits()`**: Stopped falling back to `groups[0]` when no `"gemini"` group is present so non-Gemini groups are never presented as the primary Gemini meters.
2. **`extract_gemini_session()` + `collect_limits()` fallback**: When `retrieveUserQuotaSummary` yielded no primary Gemini meter, queried `v1internal:retrieveUserQuota` (falling back to `v1internal:fetchAvailableModels`) and extracted the actual Gemini `Session (5-hour)` usage fraction and `resetTime` from `gemini-*` buckets/models. If no Gemini Session quota could be obtained from any endpoint, emitted `[]`.

### 2026-12-01 (Gemini Weekly meter + strict widget parity; see `NOTE-2026-12-01.md`)
1. **Strict Gemini-only filtering (mirroring `Cyber-Oak/grok-weekly-widget` `neon-usage-widget` commit `512c4ab`)**: `extract_limits()` accepts only Gemini groups and matches `gemini-5h` (`window: "5h"`) for `Session (5-hour)` and `gemini-weekly` (`window: "weekly"`) for `Weekly (7-day)`. Third-party (`3p` / Claude / GPT / Anthropic / OpenAI) groups and buckets are always excluded. Pre-2000 sentinel timestamps (`1970-01-01T00:00:00Z`) normalize to `""`.
2. **Read-only `agy -p /usage` fallback**: When `v1internal:retrieveUserQuotaSummary` does not return both Gemini meters for an `agy` login, `collect_limits()` invokes `agy -p /usage --output-format json --log-file /dev/null` (with `ANTIGRAVITY_*` env stripped and a process-group timeout) so both `Session (5-hour)` and `Weekly (7-day)` are reported.
3. **Malformed-bucket & no-session safeguards (Fixes A & B)**:
   - A Gemini bucket whose `remaining_fraction` / `remainingFraction` is missing, non-numeric, boolean, or outside `[0.0, 1.0]` is dropped rather than rendered as `100%` used.
   - If `gemini-weekly` is missing or malformed, `Session (5-hour)` is emitted alone.
   - If no valid `Session (5-hour)` bucket is found in any source (including the `retrieveUserQuota` / `fetchAvailableModels` fallback), `[]` (no meters) is emitted — even if `gemini-weekly` is present and valid.

## Files in this directory
- `omarchy-agent-usage-agy.orig`: Pristine backup copy of `/usr/bin/omarchy-agent-usage-agy` (`omarchy 4.5.0-3`)
- `omarchy-agent-usage-agy.backup-<date/timestamp>`: Timestamped live backups created before edits and by `apply.sh` before overwriting `/usr/bin/omarchy-agent-usage-agy`
- `omarchy-agent-usage-agy.patched`: Current patched collector script (2026-12-01)
- `omarchy-agent-usage-agy.patch`: Unified diff against `omarchy-agent-usage-agy.orig` (also mirrored uncommitted at `~/omarchy-tweaks/omarchy-agent-usage-agy.patch`)
- `NOTE-2026-12-01.md`: Detailed change note for the 2026-12-01 update and Fixes A & B
- `apply.sh`: Backs up the live file to a timestamped path and installs `omarchy-agent-usage-agy.patched` with preserved ownership (`root:root`) and mode (`0755`)
- `rollback.sh`: Restores `/usr/bin/omarchy-agent-usage-agy` from `omarchy-agent-usage-agy.orig` (or a specified backup file)

## Rollback
```bash
SUDO_ASKPASS="$HOME/.local/bin/sudo-askpass-popup" sudo -A /home/cyberoak/Work/agy-panel-patch-2026-11-26/rollback.sh
omarchy-agent-usage-update --force agy
```

## Pacman upgrade note
`/usr/bin/omarchy-agent-usage-agy` is owned by the Arch package `omarchy`. Any future `omarchy` pacman upgrade will overwrite this local patch. If the upstream package does not yet include a fix, re-apply from this folder (after checking that `omarchy-agent-usage-agy.patch` still applies cleanly to the new upstream file):
```bash
patch --dry-run -p0 < /home/cyberoak/Work/agy-panel-patch-2026-11-26/omarchy-agent-usage-agy.patch
SUDO_ASKPASS="$HOME/.local/bin/sudo-askpass-popup" sudo -A /home/cyberoak/Work/agy-panel-patch-2026-11-26/apply.sh
omarchy-agent-usage-update --force agy
```
