"""OTP provider that reads from macOS Messages chat.db.
Replaces the Telegram-based ask_telegram() helper.
"""
import os
import re
import sqlite3
import time

from cibus_daily_buy.config import log

DB = os.path.expanduser("~/Library/Messages/chat.db")
PATTERNS = [
    re.compile(r"verification code is:?\s*(\d{4,8})", re.I),
    re.compile(r"\b(\d{6})\b"),
]


def _fetch_recent(after_apple_ts: int):
    con = sqlite3.connect(f"file:{DB}?mode=ro", uri=True)
    try:
        cur = con.cursor()
        cur.execute(
            """
            SELECT date, text FROM message
            WHERE is_from_me = 0
              AND text IS NOT NULL
              AND date > ?
            ORDER BY date DESC LIMIT 5
            """,
            (after_apple_ts,),
        )
        return cur.fetchall()
    finally:
        con.close()


def _extract(text: str):
    for pat in PATTERNS:
        m = pat.search(text)
        if m:
            return m.group(1)
    return None


def read_otp_from_messages(timeout: int = 120, since_seconds: int = 60) -> str:
    """Block until a fresh OTP arrives in Messages.

    Args:
        timeout: max seconds to wait for the SMS.
        since_seconds: only consider messages received in the last N seconds
                       (avoids picking up an old OTP from an earlier run).
    Returns:
        OTP digit string.
    Raises:
        TimeoutError if no OTP appears within `timeout`.
    """
    apple_epoch = 978307200
    cutoff_unix = time.time() - since_seconds
    cutoff_apple = int((cutoff_unix - apple_epoch) * 1_000_000_000)

    deadline = time.time() + timeout
    log.info(f"[otp] waiting for SMS OTP (timeout={timeout}s)...")

    while time.time() < deadline:
        try:
            rows = _fetch_recent(cutoff_apple)
        except sqlite3.OperationalError as e:
            log.error(f"[otp] cannot read chat.db: {e}")
            raise
        for _ts, text in rows:
            otp = _extract(text or "")
            if otp:
                log.info(f"[otp] received: {otp}")
                return otp
        time.sleep(2)

    raise TimeoutError(f"No OTP received within {timeout}s")
