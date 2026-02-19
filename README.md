# telegram-clipboard

Copy text from your phone to your Linux desktop clipboard.
Send a Telegram message, paste it anywhere.

```
phone/tablet ──Telegram──▸ bot ──▸ clipboard
```

One Python file. One install command. Auto-detects Wayland and X11.

## Prerequisites

| Requirement | Notes |
|---|---|
| Python >= 3.11 | Ships with most modern distros |
| [uv](https://github.com/astral-sh/uv) | Manages deps automatically |
| Telegram bot | Free via [@BotFather](https://t.me/BotFather) — takes 30 seconds |
| **Wayland**: `wl-clipboard` | Or **X11**: `xclip` — installer checks for you |

## Install

```bash
git clone https://github.com/feltroidprime/telegram-clipboard.git
cd telegram-clipboard
./install.sh
```

The installer checks prerequisites, prompts for your bot token, validates it, detects your display server, and starts the service.

> **First time?** Create a bot: message [@BotFather](https://t.me/BotFather) on Telegram, send `/newbot`, copy the token. Then message your new bot once so it can receive messages from you.

## Usage

```bash
systemctl --user status telegram-clipboard     # status
journalctl --user -u telegram-clipboard -f     # live logs
systemctl --user restart telegram-clipboard    # restart
```

The service starts on login and restarts on failure.

## Security

- Bot token stored in `~/.config/telegram-clipboard/env` (mode `600`), never hardcoded.
- **Do not share your token.** Anyone with it can send text to your clipboard. Revoke via @BotFather (`/revoke`) if leaked.
- Set `TG_CLIP_ALLOWED_USER` to your Telegram user ID to reject messages from anyone else. Find your ID via [@userinfobot](https://t.me/userinfobot).

## Troubleshooting

| Problem | Fix |
|---|---|
| `clipboard command failed` | Wayland needs `wl-clipboard`, X11 needs `xclip`. Check `echo $XDG_SESSION_TYPE`. |
| Service keeps restarting | `journalctl --user -u telegram-clipboard -n 30` — usually a bad token or missing clipboard tool. |
| Clipboard not updating | Message the bot at least once. Check that `WAYLAND_DISPLAY` / `DISPLAY` match your session. |

## Uninstall

```bash
./uninstall.sh
```

Config at `~/.config/telegram-clipboard/` is kept. Delete it manually if you want a clean removal.

<details>
<summary>Manual setup</summary>

### 1. Create a Telegram bot

Message [@BotFather](https://t.me/BotFather), send `/newbot`, follow the prompts. Copy the token (looks like `123456789:ABCdef...`). Message your new bot once so it can receive your messages.

### 2. Store your bot token

```bash
mkdir -p ~/.config/telegram-clipboard
cat > ~/.config/telegram-clipboard/env << 'EOF'
TG_CLIP_BOT_TOKEN=<paste-your-token>
# Optional: restrict to your Telegram user ID (find via @userinfobot)
# TG_CLIP_ALLOWED_USER=123456789
EOF
chmod 600 ~/.config/telegram-clipboard/env
```

### 3. Copy the script

```bash
mkdir -p ~/.local/share/telegram-clipboard
cp telegram-clipboard.py ~/.local/share/telegram-clipboard/
```

### 4. Install the systemd service

```bash
mkdir -p ~/.config/systemd/user
cp telegram-clipboard.service ~/.config/systemd/user/

# Update paths and display variables in the service file:
# - Set ExecStart to point to your uv and script locations
# - Set XDG_SESSION_TYPE, WAYLAND_DISPLAY, DISPLAY to match your session
```

### 5. Enable and start

```bash
systemctl --user daemon-reload
systemctl --user enable --now telegram-clipboard.service
```

</details>

<details>
<summary>How it works</summary>

- Single-file Python script with [inline dependency metadata](https://packaging.python.org/en/latest/specifications/inline-script-metadata/) (PEP 723).
- `uv run` reads the `# /// script` block, installs `python-telegram-bot` into a cached venv, and runs the script.
- Detects Wayland vs X11 from `$XDG_SESSION_TYPE` and picks `wl-copy` or `xclip`. Falls back to trying both if unset.
- Long-polls Telegram for messages. Each text message is copied to the clipboard asynchronously.
- `drop_pending_updates=True` on startup so stale messages don't flood the clipboard after a restart.

</details>

## License

MIT
