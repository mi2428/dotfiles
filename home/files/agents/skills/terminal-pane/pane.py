#!/usr/bin/env python3
"""Read, send to, and watch a live terminal pane.

Backends: tmux, Herdr, and Rex.  Targets use an explicit prefix:
  tmux:0:1.0        tmux target or pane id (tmux:%3)
  herdr:w1:p1       Herdr pane id
  rex:block:<uuid>  Rex block id (or a unique block label)
Without a prefix, tmux/Herdr/Rex shapes are inferred; anything else must name a
backend with --backend.  Reads are harmless.  Writes refuse to target this
agent's own pane, and tmux writes refuse alternate-screen or copy-mode panes,
unless --force is given.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import time
from typing import Any, Iterable

DEFAULT_LINES = 120
DEFAULT_TIMEOUT = 30.0
SETTLE = 1.0


class PaneError(Exception):
    pass


def sh(argv: list[str], *, timeout: float = 15, check: bool = True,
       stdin: str | None = None) -> subprocess.CompletedProcess:
    try:
        p = subprocess.run(
            argv,
            input=stdin,
            capture_output=True,
            text=True,
            errors="replace",
            timeout=timeout,
        )
    except FileNotFoundError:
        raise PaneError(f"command not found: {argv[0]}")
    except subprocess.TimeoutExpired:
        raise PaneError(f"timed out after {timeout:g}s: {' '.join(argv[:3])}")
    if check and p.returncode != 0:
        msg = (p.stderr or p.stdout).strip()
        raise PaneError(f"{os.path.basename(argv[0])} failed: {msg}")
    return p


def maybe_json(text: str) -> Any:
    try:
        return json.loads(text)
    except Exception:
        return None


def tail(text: str, lines: int) -> str:
    text = text.replace("\r\n", "\n").rstrip("\n")
    if lines <= 0:
        return text
    parts = text.split("\n")
    return "\n".join(parts[-lines:])


def rex_cli() -> str:
    candidates = []
    bindir = os.environ.get("REX_BIN_DIR")
    if bindir:
        candidates.append(os.path.join(bindir, "rex"))
    found = shutil.which("rex")
    if found:
        candidates.append(found)
    candidates.extend([
        "/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex",
        os.path.expanduser(
            "~/Library/Application Support/com.superlogical.rex/"
            "RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
        ),
    ])
    for path in candidates:
        if path and os.path.isfile(path) and os.access(path, os.X_OK):
            return path
    raise PaneError("rex CLI not found (install it or set REX_BIN_DIR)")


def herdr_cli() -> str:
    found = shutil.which("herdr")
    if not found:
        raise PaneError("herdr command not found")
    return found


def pane_obj(backend: str, target: str, *, command: str = "",
             path: str = "", active: bool | None = None,
             label: str = "", extra: dict | None = None) -> dict:
    self_id = self_target(backend)
    obj = {
        "backend": backend,
        "target": target,
        "command": command,
        "path": path,
        "active": active,
        "label": label,
        "self": self_id is not None and self_id == target,
    }
    if extra:
        obj.update(extra)
    return obj


def self_target(backend: str) -> str | None:
    if backend == "tmux":
        return os.environ.get("TMUX_PANE")
    if backend == "herdr":
        return os.environ.get("HERDR_PANE_ID")
    if backend == "rex":
        return os.environ.get("REX_BLOCK")
    return None


# --------------------------------------------------------------------------- tmux

TMUX_FMT = "\t".join([
    "#{session_name}:#{window_index}.#{pane_index}",
    "#{pane_id}",
    "#{pane_current_command}",
    "#{pane_current_path}",
    "#{pane_active}",
    "#{window_active}",
    "#{window_name}",
    "#{pane_title}",
    "#{history_size}",
    "#{alternate_on}",
    "#{pane_in_mode}",
])


def tmux(*args: str, **kw) -> str:
    return sh(["tmux", *args], **kw).stdout


def tmux_status(target: str) -> dict:
    out = tmux("display-message", "-p", "-t", target,
               "\t".join([
                   "#{pane_id}", "#{pane_current_command}", "#{pane_current_path}",
                   "#{pane_active}", "#{alternate_on}", "#{pane_in_mode}",
                   "#{history_size}", "#{window_name}", "#{pane_title}",
               ]))
    values = out.rstrip("\n").split("\t")
    while len(values) < 9:
        values.append("")
    keys = ["pane_id", "command", "path", "active", "alternate_on",
            "pane_in_mode", "history", "window", "title"]
    return dict(zip(keys, values))


def tmux_list() -> list[dict]:
    out = tmux("list-panes", "-a", "-F", TMUX_FMT)
    panes = []
    for line in out.splitlines():
        if not line.strip():
            continue
        v = line.split("\t")
        while len(v) < 11:
            v.append("")
        target, pane_id, command, path, active, win_active, window, title, history, alt, mode = v[:11]
        panes.append(pane_obj(
            "tmux", target,
            command=command, path=path,
            active=active == "1" and win_active == "1",
            label=title or window,
            extra={
                "id": pane_id,
                "window": window,
                "window_active": win_active == "1",
                "history": int(history or 0),
                "alternate_on": alt == "1",
                "copy_mode": mode == "1",
                "self": self_target("tmux") == pane_id,
            },
        ))
    return panes


def tmux_read(target: str, lines: int, unwrap: bool) -> str:
    args = ["capture-pane", "-p", "-t", target, "-S", "-"]
    if unwrap:
        args.insert(2, "-J")
    return tail(tmux(*args, timeout=20), lines)


def tmux_status_obj(target: str) -> dict:
    st = tmux_status(target)
    return {
        "backend": "tmux",
        "target": target,
        "id": st["pane_id"],
        "command": st["command"],
        "path": st["path"],
        "active": st["active"] == "1",
        "alternate_on": st["alternate_on"] == "1",
        "copy_mode": st["pane_in_mode"] == "1",
        "history": int(st["history"] or 0),
        "window": st["window"],
        "title": st["title"],
        "self": self_target("tmux") == st["pane_id"],
    }


def tmux_guard(target: str, force: bool) -> None:
    st = tmux_status(target)
    if self_target("tmux") == st["pane_id"] and not force:
        raise PaneError("refusing to write to this agent's own tmux pane; use --force if intended")
    if not force and st["alternate_on"] == "1":
        raise PaneError("pane is on the alternate screen (editor/TUI); use --force if intended")
    if not force and st["pane_in_mode"] == "1":
        raise PaneError("pane is in copy mode; use --force if intended")


def tmux_send(target: str, text: str, enter: bool, force: bool) -> None:
    tmux_guard(target, force)
    if text:
        buf = f"omp-pane-{os.getpid()}"
        tmux("set-buffer", "-b", buf, "--", text)
        tmux("paste-buffer", "-p", "-d", "-b", buf, "-t", target)
    if enter:
        tmux("send-keys", "-t", target, "Enter")


def tmux_key(target: str, keys: Iterable[str], force: bool) -> None:
    tmux_guard(target, force)
    normalized = []
    for key in keys:
        low = key.lower()
        if low in ("enter", "return"):
            normalized.append("Enter")
        elif low in ("esc", "escape"):
            normalized.append("Escape")
        elif low == "tab":
            normalized.append("Tab")
        elif low.startswith("ctrl+"):
            normalized.append("C-" + key.split("+", 1)[1])
        elif low.startswith("alt+"):
            normalized.append("M-" + key.split("+", 1)[1])
        else:
            normalized.append(key)
    tmux("send-keys", "-t", target, "--", *normalized)


# -------------------------------------------------------------------------- herdr

def herdr(*args: str, timeout: float = 15, check: bool = True) -> str:
    return sh([herdr_cli(), *args], timeout=timeout, check=check).stdout


def unwrap_result(value: Any) -> Any:
    while isinstance(value, dict) and "result" in value:
        value = value["result"]
    if isinstance(value, dict) and "error" in value:
        err = value["error"]
        if isinstance(err, dict):
            raise PaneError(err.get("message") or json.dumps(err))
        raise PaneError(str(err))
    return value


def json_error(value: Any) -> None:
    if isinstance(value, dict) and "error" in value:
        err = value["error"]
        if isinstance(err, dict):
            raise PaneError(err.get("message") or json.dumps(err))
        raise PaneError(str(err))
    if isinstance(value, dict) and isinstance(value.get("result"), dict):
        json_error(value["result"])


def collect_panes(value: Any) -> list[dict]:
    found: list[dict] = []
    seen: set[str] = set()

    def walk(node: Any) -> None:
        if isinstance(node, dict):
            pane_id = node.get("pane_id")
            if isinstance(pane_id, str) and pane_id and pane_id not in seen:
                seen.add(pane_id)
                found.append(node)
            for child in node.values():
                walk(child)
        elif isinstance(node, list):
            for child in node:
                walk(child)

    walk(value)
    return found


def herdr_read_text(raw: str) -> str:
    value = maybe_json(raw)
    if value is None:
        return raw
    json_error(value)
    value = unwrap_result(value)
    if isinstance(value, str):
        return value
    if isinstance(value, dict):
        for key in ("content", "text", "output", "data", "stdout"):
            if isinstance(value.get(key), str):
                return value[key]
    return raw


def herdr_list() -> list[dict]:
    proc = sh([herdr_cli(), "pane", "list"], check=False)
    raw = proc.stdout if proc.stdout.strip() else proc.stderr
    value = maybe_json(raw)
    if value is None:
        raise PaneError(f"herdr pane list failed: {raw.strip()[:300]}")
    json_error(value)
    value = unwrap_result(value)
    panes = []
    for item in collect_panes(value):
        fg = item.get("foreground")
        command = ""
        if isinstance(fg, dict):
            command = fg.get("name") or ""
        command = command or item.get("command") or item.get("current_command") or ""
        path = item.get("cwd") or item.get("path") or ""
        label = item.get("title") or item.get("label") or item.get("agent_name") or ""
        pane_id = item["pane_id"]
        panes.append(pane_obj(
            "herdr", pane_id,
            command=str(command), path=str(path),
            active=bool(item.get("focused") or item.get("active")),
            label=str(label),
            extra={"id": pane_id, "raw": item},
        ))
    return panes


def herdr_status_obj(target: str) -> dict:
    raw = herdr("pane", "get", target)
    value = maybe_json(raw)
    json_error(value) if value is not None else None
    value = unwrap_result(value) if value is not None else raw
    item = value
    if isinstance(value, dict) and isinstance(value.get("pane"), dict):
        item = value["pane"]
    if not isinstance(item, dict):
        item = {}
    fg = item.get("foreground")
    command = (fg.get("name") if isinstance(fg, dict) else "") or item.get("command") or ""
    return {
        "backend": "herdr",
        "target": target,
        "id": item.get("pane_id", target),
        "command": command,
        "path": item.get("cwd") or item.get("path") or "",
        "active": bool(item.get("focused") or item.get("active")),
        "self": self_target("herdr") == target,
        "raw": value,
    }


def herdr_guard(target: str, force: bool) -> None:
    if self_target("herdr") == target and not force:
        raise PaneError("refusing to write to this agent's own Herdr pane; use --force if intended")


def herdr_send(target: str, text: str, enter: bool, force: bool) -> None:
    herdr_guard(target, force)
    if text and enter:
        herdr("pane", "run", target, text)
        return
    if text:
        herdr("pane", "send-text", target, text)
    if enter:
        herdr("pane", "send-keys", target, "enter")


def herdr_key(target: str, keys: Iterable[str], force: bool) -> None:
    herdr_guard(target, force)
    herdr("pane", "send-keys", target, *keys)


# ---------------------------------------------------------------------------- rex

_REX_SUBMIT: bool | None = None


def rex_has_submit(cli: str) -> bool:
    global _REX_SUBMIT
    if _REX_SUBMIT is None:
        help_text = sh([cli, "send", "--help"], check=False).stdout
        _REX_SUBMIT = "--submit" in help_text
    return _REX_SUBMIT


def rex(*args: str, timeout: float = 15) -> str:
    return sh([rex_cli(), *args], timeout=timeout).stdout


def rex_list(deep: bool) -> list[dict]:
    cli = rex_cli()
    sessions = json.loads(sh([cli, "ls", "--json"]).stdout).get("sessions", [])
    panes: list[dict] = []
    for session in sessions:
        sid = session.get("session_id")
        slabel = session.get("label", "")
        if not sid:
            continue
        try:
            view = json.loads(sh([cli, "api", "call", "-s", sid, "session.view"]).stdout)
        except (PaneError, json.JSONDecodeError):
            continue
        active_window = view.get("active_window_id")
        for window in view.get("windows", []):
            focus = window.get("focused_block_id")
            is_active_window = window.get("window_id") == active_window
            for layer in window.get("layers", []):
                for block in layer.get("blocks", []):
                    bid = block.get("block_id")
                    if not bid:
                        continue
                    command = ""
                    path = ""
                    if deep:
                        try:
                            raw = sh([cli, "api", "call", "-s", sid,
                                      "com.superlogical.terminal.process",
                                      json.dumps({"block_id": bid, "args": {}})]).stdout
                            proc = json.loads(raw)
                            fg = proc.get("foreground") or {}
                            command = fg.get("name") or ""
                            path = fg.get("cwd") or ""
                        except (PaneError, json.JSONDecodeError):
                            pass
                    panes.append(pane_obj(
                        "rex", bid,
                        command=command, path=path,
                        active=is_active_window and bid == focus,
                        label=block.get("label", ""),
                        extra={
                            "id": bid,
                            "session": sid,
                            "session_label": slabel,
                            "window": window.get("label", ""),
                            "window_id": window.get("window_id", ""),
                            "focused": bid == focus,
                        },
                    ))
    return panes


def rex_read(target: str, lines: int, unwrap: bool) -> str:
    args = ["capture", "-b", target, "--trim"]
    if unwrap:
        args.append("--unwrap")
    return tail(rex(*args, timeout=20), lines)


def rex_status_obj(target: str) -> dict:
    script = (
        'local t="com.superlogical.terminal"; '
        'return {process=rex.block.call(t,"process",{}), '
        'pwd=rex.block.call(t,"pwd",{}), title=rex.block.call(t,"title",{}), '
        'size=rex.block.call(t,"size",{}), input_mode=rex.block.call(t,"input_mode",{})}'
    )
    try:
        value = json.loads(rex("do", "-b", target, "-e", script, "--json"))
    except json.JSONDecodeError:
        raise PaneError("rex returned non-JSON status")
    proc = value.get("process") or {}
    fg = proc.get("foreground") or {}
    pwd = value.get("pwd") or {}
    return {
        "backend": "rex",
        "target": target,
        "id": target,
        "command": fg.get("name") or "",
        "path": pwd.get("pwd") or fg.get("cwd") or "",
        "active": True,
        "self": self_target("rex") == target,
        "title": (value.get("title") or {}).get("title", ""),
        "size": value.get("size") or {},
        "input_mode": value.get("input_mode") or {},
        "raw": value,
    }


def rex_guard(target: str, force: bool) -> None:
    if self_target("rex") == target and not force:
        raise PaneError("refusing to write to this agent's own Rex block; use --force if intended")


def rex_send(target: str, text: str, enter: bool, force: bool) -> None:
    rex_guard(target, force)
    cli = rex_cli()
    if enter and text and rex_has_submit(cli):
        sh([cli, "send", "-b", target, "--submit", "--", text])
        return
    if text:
        sh([cli, "send", "-b", target], stdin=text)
    if enter:
        sh([cli, "send-key", "-b", target, "enter"])


def rex_key(target: str, keys: Iterable[str], force: bool) -> None:
    rex_guard(target, force)
    rex("send-key", "-b", target, *keys)


# ------------------------------------------------------------------------- target

def parse_target(raw: str, backend: str | None) -> tuple[str, str]:
    if ":" in raw:
        prefix, rest = raw.split(":", 1)
        if prefix in ("tmux", "herdr", "rex") and rest:
            return prefix, rest
    if backend:
        return backend, raw
    if raw.startswith(("block:", "session:")):
        return "rex", raw
    if re.fullmatch(r"w\d+:p\d+", raw):
        return "herdr", raw
    if raw.startswith("%") or re.fullmatch(r"\d+:\d+(\.\d+)?", raw):
        return "tmux", raw
    raise PaneError(
        f"ambiguous target {raw!r}; use tmux:<target>, herdr:<pane>, or rex:<block>"
    )


def backend_read(backend: str, target: str, lines: int, unwrap: bool) -> str:
    if backend == "tmux":
        return tmux_read(target, lines, unwrap)
    if backend == "herdr":
        raw = herdr("pane", "read", target, "--source", "recent-unwrapped",
                    "--lines", str(max(lines, 1)), "--format", "text",
                    timeout=20)
        return tail(herdr_read_text(raw), lines)
    if backend == "rex":
        return rex_read(target, lines, unwrap)
    raise PaneError(f"unknown backend {backend}")


def backend_status(backend: str, target: str) -> dict:
    if backend == "tmux":
        return tmux_status_obj(target)
    if backend == "herdr":
        return herdr_status_obj(target)
    if backend == "rex":
        return rex_status_obj(target)
    raise PaneError(f"unknown backend {backend}")


def backend_send(backend: str, target: str, text: str, enter: bool, force: bool) -> None:
    if backend == "tmux":
        tmux_send(target, text, enter, force)
    elif backend == "herdr":
        herdr_send(target, text, enter, force)
    elif backend == "rex":
        rex_send(target, text, enter, force)
    else:
        raise PaneError(f"unknown backend {backend}")


def backend_key(backend: str, target: str, keys: list[str], force: bool) -> None:
    if backend == "tmux":
        tmux_key(target, keys, force)
    elif backend == "herdr":
        herdr_key(target, keys, force)
    elif backend == "rex":
        rex_key(target, keys, force)
    else:
        raise PaneError(f"unknown backend {backend}")


def backend_list(backend: str, deep: bool) -> list[dict]:
    if backend == "tmux":
        return tmux_list()
    if backend == "herdr":
        return herdr_list()
    if backend == "rex":
        return rex_list(deep)
    raise PaneError(f"unknown backend {backend}")


# ------------------------------------------------------------------------- output

def print_list(panes: list[dict], errors: dict[str, str], as_json: bool) -> None:
    if as_json:
        print(json.dumps({"panes": panes, "errors": errors}, indent=2, ensure_ascii=False))
        return
    headers = ["BACKEND", "TARGET", "COMMAND", "PATH", "ACTIVE", "SELF", "LABEL"]
    rows = []
    for p in panes:
        rows.append([
            p["backend"], p["target"], p.get("command", "")[:24],
            p.get("path", "")[:44],
            "yes" if p.get("active") else "",
            "yes" if p.get("self") else "",
            (p.get("label") or "")[:34],
        ])
    widths = [len(h) for h in headers]
    for row in rows:
        for i, cell in enumerate(row):
            widths[i] = max(widths[i], len(cell))
    print("  ".join(h.ljust(widths[i]) for i, h in enumerate(headers)).rstrip())
    for row in rows:
        print("  ".join(cell.ljust(widths[i]) for i, cell in enumerate(row)).rstrip())
    for backend, message in errors.items():
        print(f"# {backend}: {message}", file=sys.stderr)


def print_status(status: dict, as_json: bool) -> None:
    if as_json:
        print(json.dumps(status, indent=2, ensure_ascii=False))
        return
    for key in ("backend", "target", "id", "command", "path", "active",
                "self", "alternate_on", "copy_mode", "history", "title"):
        if key in status:
            print(f"{key}: {status[key]}")


# --------------------------------------------------------------------------- main

def add_common(parser: argparse.ArgumentParser) -> None:
    parser.add_argument("--json", action="store_true", help="print JSON")
    parser.add_argument("--backend", choices=["tmux", "herdr", "rex"],
                        help="force a backend when the target has no prefix")


def main(argv: list[str]) -> int:
    run_tail: list[str] = []
    if argv[:1] == ["run"] and "--" in argv:
        split = argv.index("--")
        run_tail = argv[split + 1:]
        argv = argv[:split]

    parser = argparse.ArgumentParser(
        prog="pane",
        description="Read, send to, and watch a live terminal pane.",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p_list = sub.add_parser("list", help="list panes in every live backend")
    add_common(p_list)
    p_list.add_argument("--deep", action="store_true",
                        help="also resolve Rex foreground commands (slower)")

    p_read = sub.add_parser("read", help="read a pane's screen and scrollback")
    add_common(p_read)
    p_read.add_argument("target")
    p_read.add_argument("-n", "--lines", type=int, default=DEFAULT_LINES,
                        help="lines to print; 0 prints everything")
    p_read.add_argument("--unwrap", action="store_true", help="join soft-wrapped lines")

    p_status = sub.add_parser("status", help="show one pane's state")
    add_common(p_status)
    p_status.add_argument("target")

    p_send = sub.add_parser("send", help="type text into a pane (no Enter by default)")
    add_common(p_send)
    p_send.add_argument("target")
    p_send.add_argument("--text", required=True)
    p_send.add_argument("--enter", action="store_true", help="press Enter after the text")
    p_send.add_argument("--force", action="store_true", help="allow writing to a guarded pane")

    p_key = sub.add_parser("key", help="send key presses")
    add_common(p_key)
    p_key.add_argument("target")
    p_key.add_argument("keys", nargs="+")
    p_key.add_argument("--force", action="store_true")

    p_run = sub.add_parser("run", help="send a command, wait for output to settle, print it")
    add_common(p_run)
    p_run.add_argument("target")
    p_run.add_argument("--text", help="command text; otherwise pass the command after --")
    p_run.add_argument("--timeout", type=float, default=DEFAULT_TIMEOUT)
    p_run.add_argument("--settle", type=float, default=SETTLE,
                       help="seconds without output changes before returning")
    p_run.add_argument("-n", "--lines", type=int, default=DEFAULT_LINES)
    p_run.add_argument("--force", action="store_true")

    p_wait = sub.add_parser("wait", help="wait until the pane text matches a regex")
    add_common(p_wait)
    p_wait.add_argument("target")
    p_wait.add_argument("--grep", required=True, help="Python regular expression")
    p_wait.add_argument("--timeout", type=float, default=60.0)
    p_wait.add_argument("-n", "--lines", type=int, default=DEFAULT_LINES)

    args = parser.parse_args(argv)
    as_json = getattr(args, "json", False)
    try:
        if args.command == "list":
            backends = [args.backend] if args.backend else ["tmux", "herdr", "rex"]
            panes: list[dict] = []
            errors: dict[str, str] = {}
            for backend in backends:
                try:
                    panes.extend(backend_list(backend, args.deep))
                except PaneError as exc:
                    errors[backend] = str(exc)
            print_list(panes, errors, as_json)
            return 0

        backend, target = parse_target(args.target, args.backend)

        if args.command == "read":
            text = backend_read(backend, target, args.lines, args.unwrap)
            if as_json:
                print(json.dumps({"backend": backend, "target": target, "text": text},
                                 ensure_ascii=False))
            else:
                print(text)
            return 0

        if args.command == "status":
            print_status(backend_status(backend, target), as_json)
            return 0

        if args.command == "send":
            backend_send(backend, target, args.text, args.enter, args.force)
            if as_json:
                print(json.dumps({"ok": True, "backend": backend, "target": target}))
            else:
                print(f"sent {backend}:{target}")
            return 0

        if args.command == "key":
            backend_key(backend, target, args.keys, args.force)
            if as_json:
                print(json.dumps({"ok": True, "backend": backend, "target": target}))
            else:
                print(f"sent keys {backend}:{target}")
            return 0

        if args.command == "run":
            if args.text is not None and run_tail:
                raise PaneError("give --text or a command after --, not both")
            text = args.text
            if text is None:
                if not run_tail:
                    raise PaneError("run needs --text or a command after --")
                text = shlex.join(run_tail)
            backend_send(backend, target, text, True, args.force)
            started = time.time()
            last = None
            stable_since = started
            timed_out = False
            while True:
                time.sleep(0.25)
                current = backend_read(backend, target, max(args.lines, 240), True)
                if current != last:
                    last = current
                    stable_since = time.time()
                elif time.time() - stable_since >= args.settle:
                    break
                if time.time() - started >= args.timeout:
                    timed_out = True
                    break
            result = backend_read(backend, target, args.lines, True)
            if as_json:
                print(json.dumps({"backend": backend, "target": target,
                                  "text": result, "timed_out": timed_out},
                                 ensure_ascii=False))
            else:
                print(result)
                if timed_out:
                    print(f"# timed out after {args.timeout:g}s; output may still change",
                          file=sys.stderr)
            return 0

        if args.command == "wait":
            pattern = re.compile(args.grep)
            deadline = time.time() + args.timeout
            while True:
                text = backend_read(backend, target, max(args.lines, 240), True)
                if pattern.search(text):
                    if as_json:
                        print(json.dumps({"backend": backend, "target": target,
                                          "matched": True, "text": tail(text, args.lines)},
                                         ensure_ascii=False))
                    else:
                        print(tail(text, args.lines))
                    return 0
                if time.time() >= deadline:
                    if not as_json:
                        print(tail(text, args.lines), file=sys.stderr)
                    raise PaneError(f"no match for {args.grep!r} within {args.timeout:g}s")
                time.sleep(0.3)
    except PaneError as exc:
        if as_json:
            print(json.dumps({"error": str(exc)}, ensure_ascii=False))
        else:
            print(f"pane: {exc}", file=sys.stderr)
        return 1
    except KeyboardInterrupt:
        return 130
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
