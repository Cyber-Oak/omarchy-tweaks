# Agent usage bars: automatic refresh + last-good retention (2026-12-01, infinity)

**No stock file was changed.** `/usr/bin/omarchy-agent-usage-agy` is still the
2026-12-01 patched build, sha256
`f2ee1a6ccd3db9eae786b24da808290521361f3b38f3386d9ef0687af26de7b2`. `pacman -Qkk omarchy`
shows that file as the only mismatch. Everything else here is user-level, so an
`omarchy` upgrade cannot undo it. (An upgrade WILL still revert the agy collector
patch itself. Re-apply that with `../apply.sh` as before.)

## What was added
| Path | Role |
|---|---|
| `~/.config/systemd/user/agent-usage-refresh.timer` | `OnCalendar=*:0/20` + `Persistent=true` + `OnStartupSec=75s` (enabled) |
| `~/.config/systemd/user/agent-usage-refresh.service` | oneshot → `~/.local/bin/agent-usage-refresh` (`TimeoutStartSec=12min`) |
| `~/.local/bin/agent-usage-refresh` | token keep-alive → stock `omarchy-agent-usage-update --except <disabled>` → extras `update-all`; schedules a one-shot follow-up run 30 s after the earliest token expiry; retries a degraded run (see below) |
| `~/.config/systemd/user/agent-usage-retain.path` | watches agy.json / claude-enhanced.json / grok.json (enabled) |
| `~/.config/systemd/user/agent-usage-retain.service` | oneshot → `~/.local/bin/agent-usage-retain` |
| `~/.local/bin/agent-usage-retain` | remembers live windows in `~/.local/state/agent-usage-retain/<id>.json` and restores any window a later record drops |

User plugin change: `chmod -x ~/.config/omarchy/plugins/io.github.hancengiz.agent-usage-extras/bin/omarchy-agent-usage-grok`
(`update-all` skips non-executable collectors). That writer raced the stock
grok collector on `grok.json`, labelled the meter "Weekly credits" against stock's "Weekly" (which
also confuses the extras ResetDetector), and wrote `limits: []` when its HTTP
call and log fallback failed. The stock grok collector is now the only writer.
`git -C <plugin> status` shows this as a mode change.

Reference copies: `agent-usage-refresh-2026-12-01/files/`. The records before
the change are in `agent-usage-refresh-2026-12-01/records-before/`. Undo with
`agent-usage-refresh-2026-12-01/rollback.sh`.

## Why the keep-alive
Each stock collector freezes its bar as "Limits paused" (limitsStale) as soon as
its access token lapses: agy after about 1 h, grok after about 6 h, Claude after about 8 h. None of
them renews tokens. The extras wrapper's `claude-auth-touch` never fires on
Omarchy 4.5 because it waits for "Sign-in expired", while stock now says "Limits
paused". The refresh script renews a lapsed token (one with a valid refresh token)
through the provider's own CLI, using a read-only call that makes no model request:
`agy -p /usage` (0 turns), `grok models`, and `claude-auth-touch`
(Claude Code `/status`). It shares the extras plugin's lock and cooldown file.
Each provider gets at most one attempt per 10 min. Set `AGENT_USAGE_KEEPALIVE=0`
to disable this step.

## Retention rules (agent-usage-retain)
- The stock collectors already keep their last-good limits (LimitsCache) through
  failed checks and lapsed tokens, with true reset times. The guard only covers
  records that land with windows missing. Example: the agy collector answering with `[]`
  (patch "Fix B"), which also overwrites its own LimitsCache with `[]`.
- A missing window comes back exactly as last measured, with its real `resetsAt`.
  The record gets `limitsStale=true`, `limitsFetchedAt` = the oldest measurement
  shown, `retainedLimits=[labels]`, and a note in `authHelpText`. The panel then
  shows "Last updated … ago". Nothing poses as live.
- If a window's reset time has already passed, it comes back as 0% with no reset time.
  This is the same rule as stock `open_limits()`.
- Only records of a signed-in provider are filled: `ready:true`, a real
  `limitsFetchedAt` (> 0), and not "Waiting for auth". With no access token the
  stock collectors keep their own per-account limits, or write `limits: []` with
  `limitsFetchedAt: 0` on purpose. The guard leaves those alone. It also leaves alone
  a record whose `tierLabel` differs from the remembered one (likely a different
  account). A live answer with a new `tierLabel` resets the memory.
- Memory has no age limit. After days off, a window whose reset has passed comes back
  as 0% with no reset time. A newer live answer replaces it.

## Fix pass (2026-12-01, after Grok + Neon reviews)
- **Login readiness.** A run is *degraded* if DNS does not resolve within 60 s, or if
  an agy sign-in that was readable before (`state/agent-usage-refresh/seen-agy`)
  cannot be read now (for example, the keyring is still locked). A degraded run skips
  keep-alive when offline, so it does not use up the cooldowns. It does NOT stamp
  `last-run`, so the `OnStartupSec=75s` run is not skipped. It also schedules its own
  retry in 90 s through a transient `agent-usage-refresh-followup-*` unit. That retry
  still runs if systemd merged the 75 s trigger into a run that was still active.
  Retries are capped at 5 per boot (`degraded-retries` holds `<boot_id> <n>`). When
  the cap is reached, `seen-agy` is cleared. The unit drops
  `After=graphical-session.target`: without `Wants=` it never delayed anything.
  `TimeoutStartSec` is now 12 min. The lock wait is now 240 s.
- **Follow-up expiry.** Each provider now notes one expiry: the value after renewal.
  A renewed token no longer leaves its old expiry scheduled.
- **Cooldown.** `keepalive-<name>` holds `<attempt> <expiry-at-attempt>`. An
  attempt made before the token lapsed (some CLIs renew only a lapsed token) does not
  block the first attempt after the token lapses. A failed attempt after the token
  lapsed still blocks further attempts for 10 min.
- **`set -u` safety.** All keep-alive variables are initialized, and a failed `read`
  falls back to 0.
- **Claude.** `claude-auth-touch` runs with `ANTHROPIC_API_KEY` and
  `ANTHROPIC_AUTH_TOKEN` unset.
- **Retain.** See the signed-in rule and the age rule above. Malformed or boolean
  timestamps count as 0.
- **Not fixable here.** The panel's own Quickshell timers run collectors without
  this lock. A panel scan that read a lapsed token can still overwrite a fresh
  record until the next cycle. Changing that would mean editing stock files.
- **Tests.** Sandbox harness: `agent-usage-refresh-2026-12-01/tests/` (fake
  HOME, stub CLIs; run `bash tests/run.sh`).
