#!/bin/bash
# Sandbox harness for agent-usage-refresh: fake HOME/XDG dirs, stub CLIs first on PATH.
set -u; REAL=$HOME/.local/bin/agent-usage-refresh
T=$(mktemp -d /tmp/aurf.XXXX); H=$T/home; S=$T/stub; mkdir -p $H/.local/bin $S $T/cfg $T/cache $T/state $H/.grok $H/.claude $H/.gemini/antigravity-cli
export HOME=$H XDG_CONFIG_HOME=$T/cfg XDG_CACHE_HOME=$T/cache XDG_STATE_HOME=$T/state CLAUDE_CONFIG_DIR=$H/.claude
export AGENT_USAGE_REFRESH_DNS_WAIT=2 ANTHROPIC_API_KEY=sk-test-should-be-removed LOG=$T/calls
EX=$T/cfg/omarchy/plugins/io.github.hancengiz.agent-usage-extras/bin; mkdir -p $EX
SCRIPT=$T/agent-usage-refresh
sed "s|^export PATH=\"|export PATH=\"$S:|" "$REAL" > $SCRIPT; chmod +x $SCRIPT
mk() { printf '#!/bin/bash\n%s\n' "$2" > $S/$1; chmod +x $S/$1; }
iso() { date -u -d @"$1" +%Y-%m-%dT%H:%M:%SZ; }
mk getent '[[ -f $LOG.offline ]] && exit 2; exit 0'
mk systemctl 'echo "systemctl $*" >>$LOG'
mk systemd-run 'echo "systemd-run $*" >>$LOG'
mk omarchy-agent-usage-update 'echo "stock $*" >>$LOG'
mk secret-tool '[[ -f $LOG.keyring-down ]] && exit 1; cat $HOME/agy-token 2>/dev/null || exit 1'
mk agy 'echo "agy $*" >>$LOG; [[ -f $HOME/agy-renew ]] && cp $HOME/agy-renew $HOME/agy-token; [[ -f $LOG.keyring-after ]] && touch $LOG.keyring-down; exit 0'
mk grok 'echo "grok $*" >>$LOG'
printf '#!/bin/bash\necho "touch key=${ANTHROPIC_API_KEY:-unset}" >>$LOG\n' > $EX/claude-auth-touch; chmod +x $EX/claude-auth-touch
printf 'echo "extras $*" >>$LOG\n' > $EX/update-all
SD=$T/state/agent-usage-refresh
run() { : >$LOG; "$SCRIPT" "$@" 2>&1 | grep -vE '^(agy|claude-enhanced|grok): record missing' | sed 's/^/    | /'; grep -E 'systemd-run|agy -p|grok models|touch key' $LOG | sed -E 's/--unit=[^ ]+//; s/^/    $ /'; }
now=$(date +%s)
far=$((now+3000))
echo "{\"token\":{\"expiry\":\"$(iso $far)\",\"refresh_token\":\"r\"}}" > $H/agy-token
echo "{\"acct\":{\"expires_at\":\"$(iso $((now+20000)))\",\"refresh_token\":\"r\"}}" > $H/.grok/auth.json
echo "{\"claudeAiOauth\":{\"expiresAt\":$(( (now+25000)*1000 )),\"refreshTokenExpiresAt\":0,\"refreshToken\":\"r\"}}" > $H/.claude/.credentials.json
source "$(dirname "$0")/cases.sh"
rm -rf $T
