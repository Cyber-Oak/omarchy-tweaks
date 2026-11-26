# update-check-notify

A once-a-day check for pending **pacman and AUR** updates. If there are any, it shows a notification such as "Updates available (12): 10 repo, 2 AUR package update(s) available". Clicking it opens Omarchy's own updater (`omarchy-update`) in a floating terminal.

**It never installs anything itself.** It only tells you, and you decide when to update.

## Why

Omarchy's bar indicator only watches for new Omarchy releases, not ordinary system or AUR package updates.

## How it works

- The timer fires 1 minute after login and then every hour. The script exits immediately unless 24 hours have passed since the last successful check, so a missed day is caught up as soon as you log in.
- Repo updates come from `checkupdates` (from `pacman-contrib`), AUR updates from `yay -Qua`.
- If the check fails (for example no network yet), or the notification can't be posted, the timestamp is not written, so it retries next hour.
- The notification uses **critical** urgency because that is the only level Omarchy's notification daemon keeps on screen; others disappear after a while.
- It is sent with Omarchy's `omarchy-notification-send --exec`, which stores the click command on the card itself. The script exits as soon as the card is posted, so the hourly timer is never held up by a card left on screen, and the click still works after the Omarchy shell restarts.

## Install

```bash
install -m 755 update-check-notify ~/.local/bin/
cp update-check-notify.service update-check-notify.timer ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now update-check-notify.timer
```

## Test / troubleshoot

```bash
~/.local/bin/update-check-notify --force       # check right now, ignoring the 24h limit
systemctl --user list-timers update-check-notify.timer
journalctl --user -u update-check-notify
```
