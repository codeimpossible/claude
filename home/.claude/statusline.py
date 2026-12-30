#!/usr/bin/env python3
"""Claude Code status line, Dracula colors.

  statusline.py        print the status line (reads session JSON on stdin)
  statusline.py busy   hook: a turn started
  statusline.py idle   hook: a turn ended
"""
import json
import re
import sys
import tempfile
import time
from pathlib import Path


def rgb(r, g, b):
    return f"\033[38;2;{r};{g};{b}m"


FG = rgb(248, 248, 242)
COMMENT = rgb(98, 114, 164)
CYAN = rgb(139, 233, 253)
GREEN = rgb(80, 250, 123)
ORANGE = rgb(255, 184, 108)
PINK = rgb(255, 121, 198)
PURPLE = rgb(189, 147, 249)
RED = rgb(255, 85, 85)
YELLOW = rgb(241, 250, 140)
RESET = "\033[0m"

FRAMES = "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"
CIRCLES = 10  # one circle = 10%


def busy_flag(session_id):
    safe = re.sub(r"[^A-Za-z0-9_-]", "", str(session_id)) or "default"
    return Path(tempfile.gettempdir()) / f"claude-busy-{safe}"


def spinner(session_id):
    if not busy_flag(session_id).exists():
        return f"{GREEN}✔{RESET}"
    # Pick the frame from the clock, so each redraw moves it along
    return f"{PINK}{FRAMES[int(time.time()) % len(FRAMES)]}{RESET}"


def meter(label, window):
    pct = (window or {}).get("used_percentage")
    if pct is None:
        return f"{CYAN}{label}{RESET} {COMMENT}{'○' * CIRCLES} --{RESET}"
    pct = max(0.0, min(100.0, float(pct)))
    filled = int(pct * CIRCLES / 100 + 0.5)
    color = RED if pct >= 90 else ORANGE if pct >= 75 else YELLOW if pct >= 50 else GREEN
    return (f"{CYAN}{label}{RESET} {color}{'●' * filled}"
            f"{COMMENT}{'○' * (CIRCLES - filled)} {color}{pct:.0f}%{RESET}")


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    try:
        data = json.load(sys.stdin)
    except ValueError:
        data = {}
    session_id = data.get("session_id", "default")

    if mode == "busy":
        busy_flag(session_id).touch()
        return  # print nothing: prompt-hook output is added to the conversation
    if mode == "idle":
        busy_flag(session_id).unlink(missing_ok=True)
        return

    model = (data.get("model") or {}).get("display_name") or "?"
    agent = (data.get("agent") or {}).get("name") or "main"
    limits = data.get("rate_limits") or {}
    sep = f" {COMMENT}│{RESET} "
    print(sep.join([
        f"{spinner(session_id)} {PURPLE}{model}{RESET}",
        f"{ORANGE}@{FG}{agent}{RESET}",
        meter("5h", limits.get("five_hour")),
        meter("7d", limits.get("seven_day")),
    ]))


if __name__ == "__main__":
    # The box and circle characters need UTF-8, which Windows may not default to
    sys.stdout.reconfigure(encoding="utf-8")
    main()
