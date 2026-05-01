#!/bin/bash
# Thursday morning sentinel: verify Cibus login works before the 16:00 purchase.
# Just logs in, reads balance, exits. Does NOT add to cart or buy.
set -u
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

REPO=/Users/arielcohengadol/Documents/cibus-tools/cibus-daily-buy
NOTIFY=/Users/arielcohengadol/Documents/cibus-tools/notify.sh
LOGDIR=$REPO/logs
mkdir -p "$LOGDIR"
TS=$(date +%Y%m%d_%H%M%S)
LOG=$LOGDIR/${TS}_sentinel.log

cd "$REPO"
source .venv/bin/activate

# --dry-run logs in, navigates, adds to cart, then deletes from cart (no purchase)
python3 cibus_daily_buy.py --dry-run --log-file "$LOG" 2>&1
EXIT=$?

BUDGET=$(grep -oE "Remaining budget: ₪[0-9.]+" "$LOG" | tail -1)
PLAN=$(grep -oE "Voucher plan for ₪[0-9.]+: \[.*\]" "$LOG" | tail -1)

if [ $EXIT -eq 0 ]; then
  MSG="🟢 Cibus sentinel OK (Thu 8am)
$BUDGET
$PLAN
Live purchase scheduled 16:00."
else
  MSG="🔴 Cibus sentinel FAILED (Thu 8am, exit=$EXIT)
Login or balance read broke. Manual check needed before 16:00.
Tail of log:
$(tail -15 "$LOG")"
fi

"$NOTIFY" "$MSG" || true
echo "$MSG"
exit $EXIT
