# Security Policy

## Do not commit secrets

This repository must **never** contain:

- wallet addresses
- pool usernames/logins
- passwords
- private keys / seed phrases
- API keys / tokens

Use `.env` for user-specific values. The `.env` file is intentionally gitignored.

## Verify XMRig source and binaries

Only build and run XMRig from sources you trust. If you download prebuilt binaries, verify their provenance and integrity.

## Running as a service

If you install the `systemd` service, it uses an environment file (default `/etc/xmrig.env`). Treat that file as sensitive and keep permissions restricted (the installer sets `0600`).

