#!/bin/bash
# Undo the 2026-12-01 agent-usage refresh/retention setup (no sudo needed).
set -u
systemctl --user disable --now agent-usage-refresh.timer agent-usage-retain.path
systemctl --user stop 'agent-usage-refresh-followup-*.timer' 2>/dev/null
rm -f ~/.config/systemd/user/agent-usage-refresh.{service,timer} ~/.config/systemd/user/agent-usage-retain.{service,path}
rm -f ~/.local/bin/agent-usage-refresh ~/.local/bin/agent-usage-retain
rm -rf ~/.local/state/agent-usage-refresh ~/.local/state/agent-usage-retain
systemctl --user daemon-reload
# Re-enable the extras plugin's own grok collector (second grok.json writer):
chmod +x ~/.config/omarchy/plugins/io.github.hancengiz.agent-usage-extras/bin/omarchy-agent-usage-grok
