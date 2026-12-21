#!/usr/bin/env python3
"""Print the Catppuccin flavour that matches the terminal in use.

The fish theme bootstrap calls this for every interactive shell and exports
what it prints. The first source that answers wins:

1. Herdr (`HC_TERMINAL_ID`): the theme the app draws now. Herdr panes are
   children of a long-lived herdr-core server, so both their environment and
   their OSC 11 reply describe when that server started, not the current theme.
2. `DOTFILES_CATPPUCCIN_FLAVOUR`, exported per instance by the terminal or by
   the dotfiles launchers.
3. The terminal background from OSC 11, classified as latte (light) or mocha
   (dark).

Every failure path prints nothing, so the caller can keep its dark default.
"""

from __future__ import annotations

import json
import os
import re
import select
import termios
import time
import tty

QUERY = b"\x1b]11;?\x1b\\"
RESPONSE = re.compile(
    rb"\x1b\]11;rgb:([0-9a-fA-F]{2,4})/([0-9a-fA-F]{2,4})/([0-9a-fA-F]{2,4})"
)
TIMEOUT = 0.15
FLAVOURS = ("latte", "frappe", "macchiato", "mocha")
# Herdr's built-in themes; a theme file in `themes/` is read for its background.
HERDR_PRESETS = {"graphite": "mocha", "ink": "mocha", "moss": "mocha", "paper": "latte"}


def _flavour_for_luminance(luminance: float) -> str:
    return "latte" if luminance >= 0.5 else "mocha"


def _flavour_for_hex(color: object) -> str | None:
    if not isinstance(color, str):
        return None
    digits = color.strip().lstrip("#")
    if len(digits) not in (6, 8):
        return None
    try:
        channels = [int(digits[index : index + 2], 16) / 0xFF for index in (0, 2, 4)]
    except ValueError:
        return None
    return _flavour_for_luminance(
        0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]
    )


def _named_flavour(name: str) -> str | None:
    for token in re.split(r"[^a-z]+", name.lower()):
        if token in FLAVOURS:
            return token
    return None


def _read_json_object(path: str) -> dict:
    try:
        with open(path, "rb") as handle:
            value = json.load(handle)
    except (OSError, ValueError):
        return {}
    return value if isinstance(value, dict) else {}


def _herdr_theme(home: str, settings: dict) -> object:
    layout = _read_json_object(os.path.join(home, "shared.json")).get("layout")
    if isinstance(layout, str) and layout:
        theme = _read_json_object(os.path.join(home, "layouts", f"{layout}.json")).get(
            "theme"
        )
        if theme:
            return theme
    return settings.get("theme")


def _herdr_flavour() -> str | None:
    """The flavour of the theme the Herdr app is drawing."""
    if "HC_TERMINAL_ID" not in os.environ:
        return None
    home = os.environ.get("HERDR_APP_HOME") or os.path.join(
        os.path.expanduser("~"), ".config", "herdr-app"
    )
    settings = _read_json_object(os.path.join(home, "settings.json"))
    appearance = settings.get("appearance")
    if appearance not in ("light", "dark"):
        appearance = None

    theme = _herdr_theme(home, settings)
    if isinstance(theme, dict):
        theme = theme.get(appearance) if appearance else None
    if isinstance(theme, str) and theme:
        flavour = _named_flavour(theme)
        if flavour:
            return flavour
        theme_file = _read_json_object(os.path.join(home, "themes", f"{theme}.json"))
        flavour = _flavour_for_hex(theme_file.get("background"))
        if flavour:
            return flavour
        if theme in HERDR_PRESETS:
            return HERDR_PRESETS[theme]

    if appearance:
        return "latte" if appearance == "light" else "mocha"
    return None


def _env_flavour() -> str | None:
    value = os.environ.get("DOTFILES_CATPPUCCIN_FLAVOUR", "")
    return value if value in FLAVOURS else None


def _read_response(fd: int) -> bytes:
    data = bytearray()
    deadline = time.monotonic() + TIMEOUT
    while len(data) < 256:
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            break
        ready, _, _ = select.select([fd], [], [], remaining)
        if not ready:
            break
        chunk = os.read(fd, 64)
        if not chunk:
            break
        data.extend(chunk)
        if b"\x07" in chunk or b"\x1b\\" in data:
            break
    return bytes(data)


def _background_flavour() -> str | None:
    """The flavour implied by the terminal's own background colour."""
    if os.environ.get("TERM") == "dumb":
        return None

    try:
        fd = os.open("/dev/tty", os.O_RDWR | os.O_NOCTTY)
    except OSError:
        return None

    try:
        if not os.isatty(fd):
            return None
        # Do not consume input the user already typed during shell startup.
        ready, _, _ = select.select([fd], [], [], 0)
        if ready:
            return None

        old_attributes = termios.tcgetattr(fd)
        try:
            tty.setraw(fd)
            os.write(fd, QUERY)
            response = _read_response(fd)
        finally:
            termios.tcsetattr(fd, termios.TCSADRAIN, old_attributes)

        match = RESPONSE.search(response)
        if not match:
            return None
        channels = []
        for group in match.groups():
            scale = 0xFFFF if len(group) == 4 else 0xFF
            channels.append(int(group, 16) / scale)
        return _flavour_for_luminance(
            0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]
        )
    finally:
        os.close(fd)


def main() -> None:
    for detect in (_herdr_flavour, _env_flavour, _background_flavour):
        flavour = detect()
        if flavour:
            print(flavour)
            return


if __name__ == "__main__":
    main()
