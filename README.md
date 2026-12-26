# cf-node-sg

A private-use Cloudflare Quick Tunnel + GitHub Codespaces VLESS node.

```
v2rayNG --TLS/WS--> Cloudflare Quick Tunnel --> Codespaces (Xray-core VLESS+WS) --> Internet
```

## Files

- `.devcontainer/devcontainer.json` — creates the Codespace, runs setup on create and start on boot.
- `.devcontainer/setup.sh` — downloads Xray-core and cloudflared into `~/.local/bin`.
- `.devcontainer/start.sh` — generates UUID + WS path, starts Xray on `127.0.0.1:8080`, starts the Cloudflare Quick Tunnel, builds the `vless://` link and publishes the subscription.
- `.devcontainer/publish_sub.py` — updates the subscription file in the `sub` branch through the GitHub Contents API.
- `.github/workflows/refresh.yml` — rewrites the node name in the subscription every 20 minutes.

## Runtime state (inside the Codespace)

- `~/.config/cf-node/state.json` — UUID and WebSocket path.
- `~/.config/cf-node/config.json` — Xray server config.
- `~/.config/cf-node/vless.txt` — the current `vless://` link.
- `~/.config/cf-node/sub.txt` — base64 subscription content.
- `~/.config/cf-node/publish.env` — GitHub repo + token used by `publish_sub.py`.
- `~/.config/cf-node/cloudflared.log`, `xray.log`, `start.log` — logs.
