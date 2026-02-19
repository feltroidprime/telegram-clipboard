#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SCRIPT_SRC="$SCRIPT_DIR/telegram-clipboard.py"
SERVICE_SRC="$SCRIPT_DIR/telegram-clipboard.service"

INSTALL_DIR="$HOME/.local/share/telegram-clipboard"
SCRIPT_DST="$INSTALL_DIR/telegram-clipboard.py"
SERVICE_DST="$HOME/.config/systemd/user/telegram-clipboard.service"
ENV_DIR="$HOME/.config/telegram-clipboard"
ENV_FILE="$ENV_DIR/env"

echo "telegram-clipboard installer"
echo "============================"
echo

# --- Prerequisites ---

if ! command -v python3 &>/dev/null; then
    echo "ERROR: python3 not found. Install Python 3.11+."
    exit 1
fi

if ! command -v uv &>/dev/null; then
    echo "ERROR: uv not found."
    echo "  Install: curl -LsSf https://astral.sh/uv/install.sh | sh"
    exit 1
fi

if ! command -v wl-copy &>/dev/null && ! command -v xclip &>/dev/null; then
    echo "ERROR: No clipboard tool found. Install one:"
    if command -v apt &>/dev/null; then
        echo "  sudo apt install wl-clipboard   # Wayland"
        echo "  sudo apt install xclip          # X11"
    elif command -v dnf &>/dev/null; then
        echo "  sudo dnf install wl-clipboard   # Wayland"
        echo "  sudo dnf install xclip          # X11"
    elif command -v pacman &>/dev/null; then
        echo "  sudo pacman -S wl-clipboard     # Wayland"
        echo "  sudo pacman -S xclip            # X11"
    else
        echo "  wl-clipboard (Wayland) or xclip (X11)"
    fi
    exit 1
fi

UV_BIN="$(command -v uv)"
echo "Using uv: $UV_BIN"

# --- Copy script ---

mkdir -p "$INSTALL_DIR"
cp "$SCRIPT_SRC" "$SCRIPT_DST"
echo "Installed script -> $SCRIPT_DST"

# --- Bot token ---

if [ ! -f "$ENV_FILE" ]; then
    mkdir -p "$ENV_DIR"

    echo "Create a bot: message @BotFather on Telegram, send /newbot, copy the token."
    echo "Then message your new bot once so it can receive messages from you."
    echo
    read -rp "Paste your bot token: " TOKEN

    # Validate token
    if ! curl -sf "https://api.telegram.org/bot${TOKEN}/getMe" >/dev/null 2>&1; then
        echo "ERROR: Invalid bot token. Check it and try again."
        rm -rf "$INSTALL_DIR"
        rmdir "$ENV_DIR" 2>/dev/null || true
        exit 1
    fi
    echo "Token verified."

    echo "TG_CLIP_BOT_TOKEN=$TOKEN" > "$ENV_FILE"

    read -rp "Your Telegram user ID (optional, Enter to skip): " USER_ID
    if [ -n "$USER_ID" ]; then
        echo "TG_CLIP_ALLOWED_USER=$USER_ID" >> "$ENV_FILE"
    fi

    chmod 600 "$ENV_FILE"
    echo "Saved config -> $ENV_FILE"
else
    echo "Config exists: $ENV_FILE (keeping)"
fi

# --- Install systemd service ---

mkdir -p "$(dirname "$SERVICE_DST")"
cp "$SERVICE_SRC" "$SERVICE_DST"

# Fill in paths
sed -i "s|__UV_PATH__|$UV_BIN|g" "$SERVICE_DST"
sed -i "s|__SCRIPT_PATH__|$SCRIPT_DST|g" "$SERVICE_DST"

# Detect display environment
SESSION_TYPE="${XDG_SESSION_TYPE:-wayland}"
sed -i "s|__SESSION_TYPE__|$SESSION_TYPE|g" "$SERVICE_DST"

WAYLAND="${WAYLAND_DISPLAY:-wayland-0}"
sed -i "s|__WAYLAND_DISPLAY__|$WAYLAND|g" "$SERVICE_DST"

DISP="${DISPLAY:-:0}"
sed -i "s|__X_DISPLAY__|$DISP|g" "$SERVICE_DST"

echo "Installed service -> $SERVICE_DST (session: $SESSION_TYPE)"

# --- Enable and start ---

systemctl --user daemon-reload
systemctl --user enable --now telegram-clipboard.service

echo
echo "Done! Send a message to your bot on Telegram, then paste with Ctrl+V."
echo
echo "  systemctl --user status telegram-clipboard     # check status"
echo "  journalctl --user -u telegram-clipboard -f     # live logs"
