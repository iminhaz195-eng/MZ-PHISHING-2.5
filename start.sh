#!/usr/bin/env bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"
echo "[*] Working dir: $SCRIPT_DIR"

if [ ! -f main.py ]; then
    echo "[!] main.py not found in $SCRIPT_DIR"
    exit 1
fi

command -v python3 >/dev/null 2>&1 || { echo "[!] Run: sudo apt install python3 python3-pip -y"; exit 1; }

# ─────────────────────────────────────────────────────────────
# cloudflared: Download prebuilt for Linux, build for Termux
# ─────────────────────────────────────────────────────────────
CF="$HOME/.local/bin/cloudflared"
mkdir -p "$HOME/.local/bin"
export PATH="$HOME/.local/bin:$PATH"

if [ ! -x "$CF" ] || ! "$CF" --version >/dev/null 2>&1; then
    echo "[*] cloudflared missing or broken. Installing..."
    
    if [[ "$OSTYPE" == "linux-android"* ]]; then
        # TERMUX (Android) - needs build from source for PIE
        echo "[*] Detected Termux. Building from source..."
        if ! command -v go >/dev/null 2>&1; then
            pkg install golang -y
        fi
        export GOPATH="$HOME/go"
        export PATH="$PATH:$GOPATH/bin"
        export GOFLAGS="-buildmode=pie"
        export GOTOOLCHAIN=local
        go install github.com/cloudflare/cloudflared/cmd/cloudflared@v2024.12.2
        cp "$GOPATH/bin/cloudflared" "$CF"
    else
        # LINUX VPS - just download the binary
        echo "[*] Detected Linux. Downloading prebuilt binary..."
        ARCH=$(uname -m)
        if [ "$ARCH" = "x86_64" ]; then
            curl -L -s -o "$CF" https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64
        elif [ "$ARCH" = "aarch64" ]; then
            curl -L -s -o "$CF" https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-arm64
        else
            echo "[!] Unsupported arch: $ARCH"
            exit 1
        fi
        chmod +x "$CF"
    fi

    if ! "$CF" --version >/dev/null 2>&1; then
        echo "[!] cloudflared installation failed."
        exit 1
    fi
    echo "[*] cloudflared ready: $($CF --version)"
else
    echo "[*] cloudflared OK: $($CF --version)"
fi

# ─────────────────────────────────────────────────────────────
# Python deps
# ─────────────────────────────────────────────────────────────
echo "[*] Checking Python deps..."
pip install --quiet --upgrade python-telegram-bot flask requests Pillow

echo "[*] Starting bot..."
exec python3 main.py
