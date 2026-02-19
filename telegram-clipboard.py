# /// script
# requires-python = ">=3.11"
# dependencies = ["python-telegram-bot"]
# ///
"""telegram-clipboard — Telegram-to-clipboard bridge for Linux (Wayland + X11).

Send a text message to your Telegram bot from any device and it lands in
your Linux desktop clipboard instantly. Auto-detects Wayland (wl-copy) vs
X11 (xclip). See README.md for setup instructions.
"""

import asyncio
import logging
import os
import shutil
import sys

from telegram import Update
from telegram.ext import ApplicationBuilder, MessageHandler, ContextTypes, filters

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s",
    stream=sys.stdout,
)
log = logging.getLogger(__name__)

BOT_TOKEN = os.environ["TG_CLIP_BOT_TOKEN"]
ALLOWED_USER = os.environ.get("TG_CLIP_ALLOWED_USER")

# ---------------------------------------------------------------------------
# Clipboard backend detection
# ---------------------------------------------------------------------------

def _detect_clipboard_cmd() -> list[str]:
    session = os.environ.get("XDG_SESSION_TYPE", "").lower()

    if session == "wayland" and shutil.which("wl-copy"):
        return ["wl-copy"]
    if session == "x11" and shutil.which("xclip"):
        return ["xclip", "-selection", "clipboard"]

    if shutil.which("wl-copy"):
        return ["wl-copy"]
    if shutil.which("xclip"):
        return ["xclip", "-selection", "clipboard"]

    log.error("No clipboard tool found. Install wl-clipboard (Wayland) or xclip (X11).")
    sys.exit(1)


CLIP_CMD = _detect_clipboard_cmd()
log.info("Clipboard backend: %s", CLIP_CMD[0])
if ALLOWED_USER:
    log.info("Restricted to user ID: %s", ALLOWED_USER)

# ---------------------------------------------------------------------------
# Clipboard write (async)
# ---------------------------------------------------------------------------

async def copy_to_clipboard(text: str) -> bool:
    # wl-copy: text as argument — forks to background and exits immediately.
    #   Must not pipe stderr: the forked child inherits it, blocking communicate().
    # xclip: text via stdin — reads and exits after EOF.
    try:
        if CLIP_CMD[0] == "wl-copy":
            proc = await asyncio.create_subprocess_exec(
                *CLIP_CMD, "--", text,
                stdin=asyncio.subprocess.DEVNULL,
                stdout=asyncio.subprocess.DEVNULL,
                stderr=asyncio.subprocess.DEVNULL,
            )
        else:
            proc = await asyncio.create_subprocess_exec(
                *CLIP_CMD,
                stdin=asyncio.subprocess.PIPE,
                stdout=asyncio.subprocess.DEVNULL,
                stderr=asyncio.subprocess.PIPE,
            )
        _, stderr = await asyncio.wait_for(proc.communicate(
            text.encode() if CLIP_CMD[0] != "wl-copy" else None
        ), timeout=5)
        if proc.returncode != 0:
            detail = stderr.decode().strip() if stderr else ""
            log.error("%s failed (rc=%d): %s", CLIP_CMD[0], proc.returncode, detail)
            return False
        return True
    except asyncio.TimeoutError:
        log.error("%s timed out", CLIP_CMD[0])
        proc.kill()
        return False
    except OSError as exc:
        log.error("%s error: %s", CLIP_CMD[0], exc)
        return False

# ---------------------------------------------------------------------------
# Telegram handler
# ---------------------------------------------------------------------------

async def handle(update: Update, _: ContextTypes.DEFAULT_TYPE):
    if not (update.message and update.message.text):
        return
    if ALLOWED_USER and str(update.effective_user.id) != ALLOWED_USER:
        log.warning("Rejected message from user %s", update.effective_user.id)
        return
    text = update.message.text
    if await copy_to_clipboard(text):
        log.info("Clipboard updated (%d chars)", len(text))


def main():
    app = ApplicationBuilder().token(BOT_TOKEN).build()
    app.add_handler(MessageHandler(filters.TEXT & ~filters.COMMAND, handle))
    app.run_polling(drop_pending_updates=True)


if __name__ == "__main__":
    main()
