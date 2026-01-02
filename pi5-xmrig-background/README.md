# pi5-xmrig-background

Minimal docs + scripts to run **XMRig on a Raspberry Pi 5** for learning purposes, either:
- in the foreground (interactive)
- in the background (via `nohup`)
- as a `systemd` service (auto-start on boot)

This project includes the **critical Raspberry Pi 5 stability fix**: **disable RandomX NUMA** (adds `--randomx-no-numa`) to prevent **OOM kills**.

## What this does

- Starts XMRig from an existing local build (default `~/xmrig/build/xmrig`)
- Loads user-specific values from a **local `.env`** file (not committed)
- Runs with **safe defaults** (3 threads) and writes logs to `logs/xmrig.log`
- Tracks the started process via `run/xmrig.pid` so `stop.sh` only stops *your* miner instance

## Prereqs

- Raspberry Pi 5 (or similar ARM64 host)
- Raspberry Pi OS / Debian-based distro
- XMRig already built at `~/xmrig/build/xmrig` (or override via `XMRIG_BIN`)
- Basic tools: `bash`, `nohup`, `systemd` (optional)

## Quick start

From inside this repo directory:

```bash
cp config/xmrig.env.example .env
nano .env   # fill WALLET, optionally change POOL/RIG_ID/THREADS
chmod +x scripts/*.sh

./scripts/start.sh
./scripts/status.sh
```

View logs:

```bash
tail -f logs/xmrig.log
```

Stop:

```bash
./scripts/stop.sh
```

## The Pi 5 OOM issue (and why `--randomx-no-numa` fixes it)

RandomX can enable NUMA optimizations. On Raspberry Pi 5, this can manifest as XMRig attempting **multiple dataset allocations** (commonly reported as **NUMA=8**), which can quickly exhaust RAM and trigger the Linux OOM killer. Symptoms typically look like:

- XMRig starts, then is abruptly terminated
- `dmesg` / `journalctl` shows `Out of memory: Killed process xmrig ...`

The fix is to **disable RandomX NUMA behavior**:

- `--randomx-no-numa`

This project **always** includes that flag, even if you forget to add it.

## Configuration (.env)

All user-specific settings go in `.env` (gitignored). Start from the example:

- `config/xmrig.env.example` (safe to commit)

Key values:

- **XMRIG_BIN**: path to your built XMRig binary (default is typical Pi build location)
- **POOL**: pool host:port (example uses MoneroOcean)
- **WALLET**: your wallet address / login (required; never commit it)
- **RIG_ID**: miner name shown at pool (default `pi5`)
- **THREADS**: default `3` (safe). Optionally set `4` if temps/power are stable.
- **EXTRA_ARGS**: extra flags (defaults include `--randomx-no-numa`)

## Run modes

### Foreground

```bash
./scripts/start.sh --foreground
```

### Background (default)

```bash
./scripts/start.sh
```

Logs go to `logs/xmrig.log`.

### systemd service

This repo includes:
- `systemd/xmrig.service.template` (uses `EnvironmentFile=/etc/xmrig.env`)
- `scripts/install-service.sh` (installs unit + env file, enables service)

Install:

```bash
sudo ./scripts/install-service.sh
```

Then manage it:

```bash
sudo systemctl status xmrig --no-pager
sudo systemctl restart xmrig
sudo systemctl stop xmrig
```

## Logs, stopping, and troubleshooting

- **View logs (nohup/background)**:

```bash
tail -n 200 logs/xmrig.log
```

- **View logs (systemd)**:

```bash
sudo journalctl -u xmrig -n 200 --no-pager
sudo journalctl -u xmrig -f
```

- **Check if it’s running + recent hashrate lines**:

```bash
./scripts/status.sh
```

- **Stop (PID-file tracked)**:

```bash
./scripts/stop.sh
```

### Common problems

- **“XMRIG_BIN is not executable”**: ensure you built it and the path is correct.
- **OOM kills**: confirm `--randomx-no-numa` is present (this project enforces it). Also reduce `THREADS`, close other heavy apps, add swap cautiously, or use a lighter algorithm.
- **Overheating / throttling**: start with `THREADS=3`, ensure cooling, watch `vcgencmd measure_temp` (if available) and `dmesg` for throttling. Consider reducing threads.

## Safety and ethics

Mining consumes power and generates heat. Use this for learning on hardware you own/control, and respect your local laws, power limits, and pool terms.

