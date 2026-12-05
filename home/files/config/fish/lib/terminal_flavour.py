#!/usr/bin/env python3
"""Print the Catppuccin flavour implied by the terminal background.

The fish theme bootstrap calls this only when DOTFILES_CATPPUCCIN_FLAVOUR is
unset. It asks the controlling terminal for its background colour with OSC 11
and classifies it as latte (light) or mocha (dark). Every failure path prints
nothing, so the caller can keep its dark default.
"""

from __future__ import annotations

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


def _classify(groups: tuple[bytes, bytes, bytes]) -> str:
    channels = []
    for group in groups:
        scale = 0xFFFF if len(group) == 4 else 0xFF
        channels.append(int(group, 16) / scale)
    luminance = (
        0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]
    )
    return "latte" if luminance >= 0.5 else "mocha"


def main() -> None:
    if os.environ.get("TERM") == "dumb":
        return

    try:
        fd = os.open("/dev/tty", os.O_RDWR | os.O_NOCTTY)
    except OSError:
        return

    try:
        if not os.isatty(fd):
            return
        # Do not consume input the user already typed during shell startup.
        ready, _, _ = select.select([fd], [], [], 0)
        if ready:
            return

        old_attributes = termios.tcgetattr(fd)
        try:
            tty.setraw(fd)
            os.write(fd, QUERY)
            response = _read_response(fd)
        finally:
            termios.tcsetattr(fd, termios.TCSADRAIN, old_attributes)

        match = RESPONSE.search(response)
        if match:
            print(_classify(match.groups()))
    finally:
        os.close(fd)


if __name__ == "__main__":
    main()
