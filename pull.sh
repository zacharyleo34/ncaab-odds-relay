#!/usr/bin/env bash
# Cloud odds relay. Runs on GitHub Actions every 30 minutes and makes the same request the Mac makes
# (The Odds API, NCAAB moneylines, US books). Each pull is saved gzipped as odds/<YYYYMMDD>/<YYYYMMDDTHHMMZ>.json.gz,
# named by the UTC minute it was pulled, so the Mac can use it later with its true timestamp.
set -euo pipefail
shopt -s nullglob
: "${ODDS_API_KEY:?add ODDS_API_KEY under Settings > Secrets and variables > Actions}"
FLOOR=1500          # same floor as the Mac (config: odds_live_min_remaining)
API=https://api.the-odds-api.com/v4/sports/basketball_ncaab

if [[ -f credits.txt ]] && (( $(cat credits.txt) < FLOOR )); then
  echo "Credits $(cat credits.txt) below $FLOOR: not pulling."; exit 0
fi

# Free call (does not use credits): is any game starting in the next 16 hours?
from=$(date -u +%Y-%m-%dT%H:%M:%SZ); to=$(date -u -d '+16 hours' +%Y-%m-%dT%H:%M:%SZ)
n=$(curl -fsS --retry 3 --retry-all-errors "$API/events?apiKey=$ODDS_API_KEY&commenceTimeFrom=$from&commenceTimeTo=$to" | jq length)
if (( n == 0 )); then echo "No games in the next 16 hours: not pulling."; exit 0; fi

ts=$(date -u +%Y%m%dT%H%MZ); day=${ts:0:8}
mkdir -p "odds/$day"
curl -fsS --retry 3 --retry-all-errors -D headers.txt -o "odds/$day/$ts.json" \
  "$API/odds?apiKey=$ODDS_API_KEY&regions=us&markets=h2h&oddsFormat=american"
jq -e 'type == "array"' "odds/$day/$ts.json" > /dev/null
gzip -9 -f "odds/$day/$ts.json"
rem=$(grep -i '^x-requests-remaining:' headers.txt | tr -d '\r' | awk '{print $2}')
used=$(grep -i '^x-requests-used:' headers.txt | tr -d '\r' | awk '{print $2}')
rm -f headers.txt
echo "${rem:-0}" > credits.txt
printf '{"path": "odds/%s/%s.json.gz", "pulled_at_utc": "%s", "games_next_16h": %s, "x-requests-remaining": "%s", "x-requests-used": "%s"}\n' \
  "$day" "$ts" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$n" "$rem" "$used" >> manifest.jsonl
echo "Saved odds/$day/$ts.json.gz ($n games ahead, $rem credits left)"

# Keep the repo small: drop days older than 45 days (the Mac has long since copied them).
cutoff=$(date -u -d '-45 days' +%Y%m%d)
for d in odds/*/; do
  d=${d%/}; [[ ${d#odds/} < $cutoff ]] && rm -rf "$d"
done
exit 0
