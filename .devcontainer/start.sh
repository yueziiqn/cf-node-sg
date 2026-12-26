#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$HOME/.local/bin"
STATE="$HOME/.config/cf-node"
mkdir -p "$STATE"

exec > >(tee -a "$STATE/start.log") 2>&1
echo "[start] $(date -u +%FT%TZ) begin"

if [ ! -x "$BIN/xray" ] || [ ! -x "$BIN/cloudflared" ]; then
  bash "$ROOT/.devcontainer/setup.sh"
fi

if [ ! -f "$STATE/state.json" ]; then
  python3 - "$STATE/state.json" <<'PY'
import json, secrets, sys, uuid
json.dump({"uuid": str(uuid.uuid4()), "ws_path": "/" + secrets.token_hex(8)}, open(sys.argv[1], "w"))
PY
fi

UUID="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["uuid"])' "$STATE/state.json")"
WSPATH="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["ws_path"])' "$STATE/state.json")"

python3 - "$STATE/config.json" "$UUID" "$WSPATH" <<'PY'
import json, sys
cfg = {
  "log": {"loglevel": "warning"},
  "inbounds": [{
    "listen": "127.0.0.1",
    "port": 8080,
    "protocol": "vless",
    "settings": {
      "clients": [{"id": sys.argv[2], "flow": ""}],
      "decryption": "none"
    },
    "streamSettings": {
      "network": "ws",
      "security": "none",
      "wsSettings": {"path": sys.argv[3]}
    }
  }],
  "outbounds": [{"protocol": "freedom", "settings": {}}]
}
json.dump(cfg, open(sys.argv[1], "w"), indent=2)
PY

pkill -f "$BIN/xray run -c $STATE/config.json" 2>/dev/null || true
pkill -f "$BIN/cloudflared tunnel --no-autoupdate --protocol http2 --url http://127.0.0.1:8080" 2>/dev/null || true
sleep 1

nohup "$BIN/xray" run -c "$STATE/config.json" > "$STATE/xray.log" 2>&1 < /dev/null &
echo $! > "$STATE/xray.pid"
sleep 2
if ! kill -0 "$(cat "$STATE/xray.pid")" 2>/dev/null; then
  echo "[start] xray failed to start"
  cat "$STATE/xray.log"
  exit 1
fi

rm -f "$STATE/cloudflared.log"
nohup "$BIN/cloudflared" tunnel --no-autoupdate --protocol http2 --url "http://127.0.0.1:8080" > "$STATE/cloudflared.log" 2>&1 < /dev/null &
echo $! > "$STATE/cloudflared.pid"

HOST=""
for i in $(seq 1 90); do
  HOST="$(grep -oE 'https://[a-zA-Z0-9.-]+\.trycloudflare\.com' "$STATE/cloudflared.log" | head -n 1 | sed 's#^https://##' || true)"
  [ -n "$HOST" ] && break
  sleep 2
done

if [ -z "$HOST" ]; then
  echo "[start] no tunnel hostname after 180s"
  tail -n 80 "$STATE/cloudflared.log" || true
  exit 1
fi

echo "[start] tunnel host: $HOST"

python3 - "$STATE" "$UUID" "$WSPATH" "$HOST" <<'PY'
import base64, pathlib, sys, urllib.parse
state, uid, path, host = sys.argv[1:5]
link = ("vless://" + uid + "@" + host + ":443?encryption=none&security=tls&sni=" + host +
        "&type=ws&host=" + host + "&path=" + urllib.parse.quote(path, safe="") +
        "&fp=chrome#CF-SG")
pathlib.Path(state, "vless.txt").write_text(link + "\n")
pathlib.Path(state, "sub.txt").write_text(base64.b64encode(link.encode()).decode() + "\n")
print("[start] vless link written: " + link)
PY

if [ -f "$STATE/publish.env" ]; then
  set -a
  # shellcheck disable=SC1091
  . "$STATE/publish.env"
  set +a
  python3 "$ROOT/.devcontainer/publish_sub.py" "$HOST" || echo "[start] publish failed"
else
  echo "[start] publish.env not found; subscription not published"
fi

echo "[start] $(date -u +%FT%TZ) done"
