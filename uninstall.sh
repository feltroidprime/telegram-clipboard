#!/usr/bin/env bash
set -euo pipefail

echo "Uninstalling telegram-clipboard..."

systemctl --user disable --now telegram-clipboard.service 2>/dev/null || true
rm -f "$HOME/.config/systemd/user/telegram-clipboard.service"
rm -rf "$HOME/.local/share/telegram-clipboard"
systemctl --user daemon-reload

echo "Removed service and script."
echo "Config kept at ~/.config/telegram-clipboard/ (delete manually if desired)."
