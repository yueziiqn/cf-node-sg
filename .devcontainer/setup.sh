#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$HOME/.local/bin"
STATE="$HOME/.config/cf-node"
mkdir -p "$BIN" "$STATE"

ARCH="$(uname -m)"
case "$ARCH" in
  x86_64|amd64)
    XRAY_ASSET="Xray-linux-64.zip"
    CF_ASSET="cloudflared-linux-amd64"
    ;;
  aarch64|arm64)
    XRAY_ASSET="Xray-linux-arm64-v8a.zip"
    CF_ASSET="cloudflared-linux-arm64"
    ;;
  *)
    echo "[setup] unsupported architecture: $ARCH" >&2
    exit 1
    ;;
esac

if [ ! -x "$BIN/xray" ]; then
  echo "[setup] downloading Xray-core: $XRAY_ASSET"
  curl -fL --retry 3 --retry-delay 2 --connect-timeout 20 \
    -o /tmp/xray.zip \
    "https://github.com/XTLS/Xray-core/releases/latest/download/$XRAY_ASSET"
  rm -rf /tmp/xray-unpack && mkdir -p /tmp/xray-unpack
  python3 -m zipfile -e /tmp/xray.zip /tmp/xray-unpack
  install -m 0755 /tmp/xray-unpack/xray "$BIN/xray"
  rm -f /tmp/xray.zip
  rm -rf /tmp/xray-unpack
fi

if [ ! -x "$BIN/cloudflared" ]; then
  echo "[setup] downloading cloudflared: $CF_ASSET"
  curl -fL --retry 3 --retry-delay 2 --connect-timeout 20 \
    -o "$BIN/cloudflared" \
    "https://github.com/cloudflare/cloudflared/releases/latest/download/$CF_ASSET"
  chmod 0755 "$BIN/cloudflared"
fi

"$BIN/xray" version | head -n 1
"$BIN/cloudflared" --version
