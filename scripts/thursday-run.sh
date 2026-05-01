#!/bin/bash
# Thursday Cibus run: read balance, notify via SMS/iMessage, purchase vouchers.
# Called by Clawpilot automation.
set -u
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

REPO=/Users/arielcohengadol/Documents/cibus-tools/cibus-daily-buy
NOTIFY=/Users/arielcohengadol/Documents/cibus-tools/notify.sh
LOGDIR=$REPO/logs
mkdir -p "$LOGDIR"
TS=$(date +%Y%m%d_%H%M%S)
LOG=$LOGDIR/${TS}_thursday.log

cd "$REPO"
source .venv/bin/activate

# Run the live purchase
python3 cibus_daily_buy.py --log-file "$LOG" 2>&1
EXIT=$?

# Pull final summary lines
SUMMARY=$(grep -E "Remaining budget|Voucher plan|Added ₪|Purchase completed|Fatal error|Budget too low" "$LOG" | tail -10)

if [ $EXIT -eq 0 ]; then
  MSG="✅ Cibus Thursday: purchase complete.
$SUMMARY"
else
  MSG="⚠️ Cibus Thursday: failed (exit=$EXIT).
$SUMMARY"
fi

"$NOTIFY" "$MSG" || true
echo "$MSG"
exit $EXIT
