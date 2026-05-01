# cibus-auto-buy

Fully unattended weekly Cibus / Pluxee Israel voucher purchases on macOS.

- - - - 
Built on top of [`AdirTuval/cibus-daily-buy`](https://github.com/AdirTuval/cibus-daily-buy) with patches for multi-voucher purchases and macOS-native OTP handling.

See **[SKILL.md](./SKILL.md)** for the full setup guide.

## Quick start

```bash
git clone https://github.com/AdirTuval/cibus-daily-buy.git ~/Documents/cibus-tools/cibus-daily-buy
cd ~/Documents/cibus-tools/cibus-daily-buy
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt && playwright install chromium
```

Then apply the patches in [`patches/`](./patches), copy [`scripts/`](./scripts) to `~/Documents/cibus-tools/`, edit `PHONE` in `notify.sh`, and follow SKILL.md.

## Disclaimer

LIVE mode actually charges your weekly Cibus budget. Use the sentinel dry-run first.
Tested only on macOS Sequoia (Apple Silicon). Israel-only Pluxee tenant.

## License

MIT
