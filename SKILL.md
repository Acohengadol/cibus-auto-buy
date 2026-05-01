# Cibus Auto-Buy Skill

Automates weekly Cibus / Pluxee Israel voucher purchases. Reads the user's remaining weekly budget, splits it into voucher denominations greedily, and checks out at a chosen restaurant page — fully unattended, including 2FA OTP read from macOS Messages.

## Architecture

```
┌─ scheduler (Clawpilot automation) ──────────┐
│  Thu 08:00 → thursday-sentinel.sh (dry run) │
│  Thu 16:00 → thursday-run.sh    (live buy)  │
└─────────────────────────────────────────────┘
                    │
                    ▼
        cibus-daily-buy (patched fork of AdirTuval/cibus-daily-buy)
            ├── login.py    — uses macos_otp.py instead of Telegram
            ├── purchase.py — compute_voucher_plan() greedy split
            └── run.py      — loops add_to_cart() per plan entry
                    │
                    ▼
            notify.sh → Messages.app (iMessage, SMS fallback)
```

## Required prerequisites (one-time, on user's Mac)

1. **macOS** (Messages.app + chat.db are macOS-only).
2. **Python 3.9+** (`/opt/homebrew/bin/python3`) with `venv`.
3. **Full Disk Access** for the agent process (Clawpilot/Terminal):
   - System Settings → Privacy & Security → Full Disk Access → enable for Clawpilot.
   - Required to read `~/Library/Messages/chat.db` for OTP.
4. **Automation permission** for the agent → Messages:
   - System Settings → Privacy & Security → Automation → Clawpilot → Messages.
5. **iMessage signed in** with the user's Apple ID; user's phone reachable via SMS handoff (iPhone nearby) or iMessage.
6. **Cibus account credentials** + a phone number on file that receives SMS OTPs to that same Apple ID.
7. **"Remember this device"** checked on first 2FA login (Playwright persistent context will reuse session).

## Repo layout (created under `~/Documents/cibus-tools/`)

```
cibus-tools/
├── cibus-daily-buy/             # cloned + patched fork
│   ├── .venv/                   # python venv (chromium + deps installed)
│   ├── .env                     # CIBUS_USERNAME, CIBUS_PASSWORD, RESTAURANT_URL (chmod 600)
│   ├── cibus_daily_buy/
│   │   ├── login.py             # patched: reads OTP from chat.db
│   │   ├── purchase.py          # patched: compute_voucher_plan(), multi-voucher add_to_cart
│   │   ├── run.py               # patched: skips DISPLAY check on macOS
│   │   └── macos_otp.py         # NEW — chat.db poller
│   └── logs/                    # per-run logs
├── notify.sh                    # iMessage/SMS sender (osascript)
├── read_otp.py                  # standalone CLI OTP reader (debugging)
├── thursday-run.sh              # Thu 16:00 live purchase
└── thursday-sentinel.sh         # Thu 08:00 dry-run sanity check
```

## Setup

```bash
mkdir -p ~/Documents/cibus-tools && cd ~/Documents/cibus-tools
git clone https://github.com/AdirTuval/cibus-daily-buy.git
cd cibus-daily-buy
/opt/homebrew/bin/python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
playwright install chromium
```

Write `.env` with `chmod 600`:
```
CIBUS_USERNAME=you@example.com
CIBUS_PASSWORD=your_password
RESTAURANT_URL=https://consumers.pluxee.co.il/restaurants/pickup/restaurant/33208
```

## Patches (apply on top of upstream `AdirTuval/cibus-daily-buy`)

### 1. `cibus_daily_buy/macos_otp.py` (new file)

See [`patches/macos_otp.py`](./patches/macos_otp.py).

```python
"""Read Cibus OTP from macOS Messages chat.db. Requires Full Disk Access."""
import os, re, sqlite3, time

CHAT_DB = os.path.expanduser("~/Library/Messages/chat.db")
APPLE_EPOCH = 978307200
OTP_RE = re.compile(r"verification code is:\s*(\d{4,8})", re.IGNORECASE)

def read_otp_from_messages(timeout=120, since_seconds=60, poll=2.0) -> str:
    deadline = time.time() + timeout
    cutoff_apple = int((time.time() - since_seconds - APPLE_EPOCH) * 1e9)
    while time.time() < deadline:
        try:
            conn = sqlite3.connect(f"file:{CHAT_DB}?mode=ro", uri=True)
            cur = conn.execute(
                "SELECT text FROM message WHERE is_from_me=0 AND text IS NOT NULL "
                "AND date>? ORDER BY date DESC LIMIT 20", (cutoff_apple,))
            for (text,) in cur:
                m = OTP_RE.search(text or "")
                if m:
                    conn.close()
                    return m.group(1)
            conn.close()
        except sqlite3.OperationalError:
            pass
        time.sleep(poll)
    raise TimeoutError(f"No OTP in Messages within {timeout}s")
```

### 2. `cibus_daily_buy/login.py`
```python
# from cibus_daily_buy.telegram import ask_telegram
from cibus_daily_buy.macos_otp import read_otp_from_messages
```
In `_handle_otp`:
```python
otp = read_otp_from_messages(timeout=120, since_seconds=180)
```

### 3. `cibus_daily_buy/purchase.py`
```python
def compute_voucher_plan(budget: float, denoms=(200, 100, 30)) -> list[int]:
    plan, remaining = [], int(budget)
    for d in sorted(denoms, reverse=True):
        while remaining >= d:
            plan.append(d); remaining -= d
    return plan
```
Make `check_budget()` return float.

### 4. `cibus_daily_buy/run.py`
```python
plan = compute_voucher_plan(budget)
log.info(f"Voucher plan for ₪{budget}: {plan}")
if not plan:
    log.warning("Budget too low — no vouchers to buy"); return
for amt in plan:
    add_to_cart(page, amt)
```
Skip DISPLAY check on macOS:
```python
if sys.platform != "darwin" and not os.environ.get("DISPLAY"):
    sys.exit("No DISPLAY")
```

## Wrapper scripts

Copy [`scripts/notify.sh`](./scripts/notify.sh), [`scripts/thursday-run.sh`](./scripts/thursday-run.sh), [`scripts/thursday-sentinel.sh`](./scripts/thursday-sentinel.sh) to `~/Documents/cibus-tools/`.

Edit `PHONE="+972XXXXXXXXX"` in `notify.sh` with your number.

## Scheduling

Use your scheduler of choice (Clawpilot automations, `launchd`, `cron`):

1. **Sentinel** — every Thursday at 08:00 → `~/Documents/cibus-tools/thursday-sentinel.sh`
2. **Live purchase** — every Thursday at 16:00 → `~/Documents/cibus-tools/thursday-run.sh`

## Validation

```bash
~/Documents/cibus-tools/thursday-sentinel.sh
```
- [ ] Login succeeds (browser may prompt for OTP first time).
- [ ] OTP auto-extracted from Messages within 120s.
- [ ] Balance number printed.
- [ ] Voucher plan matches expectation (e.g., 360 → [200,100,30,30]).
- [ ] iMessage 🟢 received.

## Troubleshooting

- **`chat.db` locked** → grant Full Disk Access.
- **`osascript` hangs** → ensure Automation permission is granted.
- **OTP not found** → widen `OTP_RE` in `macos_otp.py`.
- **Session expired** → delete `.playwright-profile/`, re-login interactively, check "remember this device".
- **Restaurant denominations changed** → verify via sentinel dry-run.

## Notes / known limits

- Tested only on macOS (Apple Silicon, Sequoia+).
- Israel-only Pluxee tenant (`consumers.pluxee.co.il`).
- LIVE flow actually charges your weekly budget — sentinel is the safety net.
- Greedy split assumes restaurant offers all denominations; falls back gracefully (drops remainder under min denom).
