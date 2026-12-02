echo "A) offline at login -> degraded, keep-alive skipped, no last-run, retry scheduled"
touch $LOG.offline; run; echo "    last-run: $(cat $SD/last-run 2>/dev/null || echo none); retries: $(cut -d' ' -f2 $SD/degraded-retries)"
echo "B) immediate re-run (OnStartupSec) is NOT skipped; now online -> healthy, stamps last-run"
rm -f $LOG.offline; run; echo "    last-run: $([[ -f $SD/last-run ]] && echo stamped || echo none); retries file: $([[ -f $SD/degraded-retries ]] && echo present || echo cleared)"
echo "C) run within MIN_GAP after a healthy run -> skipped"; run
rm -f $SD/last-run
echo "D) agy sign-in seen before, now unreadable (keyring locked) -> degraded"
mv $H/agy-token $H/agy-token.bak; touch $LOG.keyring-down; run; rm -f $LOG.keyring-down; mv $H/agy-token.bak $H/agy-token; rm -f $SD/last-run
echo "E) agy within margin, renewal works -> follow-up from NEW expiry (not old)"
echo "{\"token\":{\"expiry\":\"$(iso $((now+200)))\",\"refresh_token\":\"r\"}}" > $H/agy-token
echo "{\"token\":{\"expiry\":\"$(iso $((now+900)))\",\"refresh_token\":\"r\"}}" > $H/agy-renew
run; rm -f $SD/last-run $H/agy-renew $SD/keepalive-agy
echo "F) agy pre-expiry attempt that did not renew -> post-expiry attempt still allowed"
now=$(date +%s)
echo "{\"token\":{\"expiry\":\"$(iso $((now+200)))\",\"refresh_token\":\"r\"}}" > $H/agy-token
run; echo "    stamp: $(cat $SD/keepalive-agy) (t < texp)"; rm -f $SD/last-run
# simulate time passing to after expiry: shift stamp back 230s and token expiry to the past
read t texp < $SD/keepalive-agy; echo "$((t-230)) $((texp-230))" > $SD/keepalive-agy
echo "{\"token\":{\"expiry\":\"$(iso $((now-30)))\",\"refresh_token\":\"r\"}}" > $H/agy-token
sed -i "s/ .*/ $(date -d "$(iso $((now-30)))" +%s)/" $SD/keepalive-agy
run; rm -f $SD/last-run
echo "G) and a post-expiry attempt that failed DOES block the next one (cooldown)"; run; rm -f $SD/last-run $SD/keepalive-agy
echo "H) keyring fails on the post-renewal read -> no unbound-variable crash"
touch $LOG.keyring-after; run; echo "    exit: ${PIPESTATUS[0]}"; rm -f $LOG.keyring-after $LOG.keyring-down $SD/last-run $SD/keepalive-agy
echo "{\"token\":{\"expiry\":\"$(iso $far)\",\"refresh_token\":\"r\"}}" > $H/agy-token
echo "I) claude creds empty file -> 'unreadable', no crash"; : > $H/.claude/.credentials.json; run; rm -f $SD/last-run
echo "J) claude lapsed -> claude-auth-touch runs with ANTHROPIC_API_KEY removed"
echo "{\"claudeAiOauth\":{\"expiresAt\":$(( (now-60)*1000 )),\"refreshTokenExpiresAt\":0,\"refreshToken\":\"r\"}}" > $H/.claude/.credentials.json; run; rm -f $SD/last-run
echo "K) degraded retries cap at 5 per boot, then seen-agy cleared"
touch $LOG.offline; for i in 1 2 3 4 5 6; do "$SCRIPT" >/dev/null 2>&1; done; echo "    retries: $(cat $SD/degraded-retries | cut -d' ' -f2); seen-agy: $([[ -f $SD/seen-agy ]] && echo present || echo cleared)"; rm -f $LOG.offline
