#!/data/data/com.termux/files/usr/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"
echo "[*] Working dir: $SCRIPT_DIR"

if [ ! -f main.py ]; then
    echo "[!] main.py not found in $SCRIPT_DIR"
    exit 1
fi

command -v python >/dev/null 2>&1 || { echo "[!] Run: pkg install python -y"; exit 1; }

# ─────────────────────────────────────────────────────────────
# cloudflared: verify binary actually runs; if not, build from source
# ─────────────────────────────────────────────────────────────
CF="$HOME/.local/bin/cloudflared"
mkdir -p "$HOME/.local/bin"
export PATH="$HOME/.local/bin:$PATH"

need_build=0
if [ ! -x "$CF" ]; then
    echo "[*] cloudflared missing."
    need_build=1
elif ! "$CF" --version >/dev/null 2>&1; then
    echo "[!] cloudflared exists but won't execute (non-PIE on Android)."
    need_build=1
fi

if [ "$need_build" = "1" ]; then
    echo "[*] Building cloudflared from source (first time: 5-15 min)..."

    if ! command -v go >/dev/null 2>&1; then
        echo "[*] Installing golang..."
        pkg install golang -y
    fi

    export GOPATH="$HOME/go"
    export PATH="$PATH:$GOPATH/bin"
    export GOFLAGS="-buildmode=pie"
    export GOTOOLCHAIN=local      # stop Go from trying to download 1.27.2

    # pin to a tag that compiles with Termux's Go 1.26.x
    VERSIONS=(
        "v2025.2.1"
        "v2025.1.0"
        "v2024.12.2"
        "v2024.10.0"
    )

    built=0
    for v in "${VERSIONS[@]}"; do
        echo "[*] Trying cloudflared@$v ..."
        if go install "github.com/cloudflare/cloudflared/cmd/cloudflared@$v" 2>&1; then
            if "$GOPATH/bin/cloudflared" --version >/dev/null 2>&1; then
                echo "[*] Built OK with $v"
                built=1
                break
            fi
        fi
        echo "[!] $v failed, trying next..."
    done

    if [ "$built" != "1" ]; then
        echo "[!] All pinned versions failed to build."
        echo "[!] Paste the last error to Fishik."
        exit 1
    fi

    cp "$GOPATH/bin/cloudflared" "$CF"
    chmod +x "$CF"

    if ! "$CF" --version >/dev/null 2>&1; then
        echo "[!] Built binary still won't execute on this Android."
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
exec python main.py
