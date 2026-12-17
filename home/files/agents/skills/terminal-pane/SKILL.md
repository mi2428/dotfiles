---
name: terminal-pane
description: Inspect, send to, and watch a live terminal pane in tmux, Herdr, or Rex. Use when the user points at another pane or window ("right pane", "the tmux one", "that Herdr pane"), asks what is happening there, asks you to run a command in it, or asks you to check the result of work in it. Also use for reading a pane's scrollback and waiting for a log line. Do not use for editing files or for a pane that is this agent's own terminal.
---

# Terminal Pane

`pane` is the single entry point. It hides the Rex/Herdr/tmux API differences
and refuses unsafe writes. Reads are always safe; writes are the user's live
work, so confirm destructive commands first.

The helper lives at `~/.local/bin/pane` (home-manager). If it is missing:

```sh
python3 ~/.agents/skills/terminal-pane/pane.py --help
```

## Resolve the target once

```sh
pane list                 # all live backends; tmux, herdr, and rex
pane list --deep          # slower: also resolve Rex foreground commands
pane list --json          # machine-readable
```

Targets are explicit:

| Backend | Target form | Example |
|---|---|---|
| tmux | `tmux:<tmux-target-or-pane-id>` | `tmux:0:1.0`, `tmux:%3` |
| Herdr | `herdr:<pane-id>` | `herdr:w1:p1` |
| Rex | `rex:<block-id-or-label>` | `rex:block:01a2…` |

`pane list` prints both layers when tmux runs inside a Rex block: the Rex block
(the rendered tmux client) and the tmux panes (the real work). Prefer the tmux
target for per-window or per-pane control; use the Rex target when you only need
what the tmux client currently renders.

Labels are not unique in Rex (many blocks are named `shell`). Prefer the block
ID from `pane list`. Re-resolve after the user moves panes; IDs stay stable but
the layout does not.

## The loop

```sh
# 1. Look
pane read tmux:0:1.0 --lines 120
pane status tmux:0:1.0 --json

# 2. Act (approval first for destructive or unknown commands)
pane send tmux:0:1.0 --text 'make test' --enter
pane send tmux:0:1.0 --text 'git status'          # type only, no Enter
pane key  tmux:0:1.0 ctrl+c

# 3. Wait and read the result
pane wait tmux:0:1.0 --grep 'PASS|FAIL' --timeout 120 --lines 160
pane run  tmux:0:1.0 --text 'make test' --timeout 300 --lines 160
```

`pane run` sends the text and Enter, then polls until the pane output has been
stable for `--settle` seconds (default 1) or `--timeout` passes. It reports
`timed_out` but cannot know the command's exit status. For long builds, prefer
`pane send` + `pane wait --grep` over a long `run`.

`pane run TARGET -- command...` also works; the arguments are joined with
`shlex.join`, so the shell sees the original quoting:

```sh
pane run tmux:0:1.0 -- echo "hello world"
```

## Reading rules

- `--lines N` is the tail, not the whole scrollback. `--lines 0` prints
  everything the backend returns.
- `--unwrap` joins soft-wrapped lines. Use it for logs; leave it off when the
  visual layout matters.
- tmux reads include the visible screen and its history (`capture-pane -S -`).
  Herdr reads `recent-unwrapped` by default. Rex reads the block's screen plus
  its scrollback (up to ~64 MiB).
- Pane text can contain secrets (tokens, env dumps). Redact before quoting it
  into chat or a model prompt.

## Writing rules

- **Read-only by default.** Ask the user before `rm`, `git push`, package
  managers, `sudo`, any write outside the repository, or anything you do not
  understand.
- `pane` refuses to write to this agent's own pane. It also refuses tmux panes
  on the alternate screen (vim, lazygit, less) or in copy mode, unless
  `--force`.
- Do not inject input while the user is typing. Prefer a scratch pane or a
  tmux window you created; otherwise `send` only after the prompt is idle.
- Never send `Enter` as a separate step after a half-typed line unless that is
  intentional. `send` without `--enter` is the safe default.
- For a TUI, sending text can be interpreted as keys. Read the screen first and
  use `pane key` for named keys.

## Backend notes

- **tmux**: full history per pane, stable pane IDs (`%N`), window/pane targets.
  `pane status` exposes `alternate_on`, `copy_mode`, and `history`.
- **Herdr**: pane IDs look like `w1:p1`. If no server is running, `pane list`
  reports it and the other backends still work. Use `pane wait` rather than
  tight polling; Herdr also has a native wait, which the helper uses only for
  its own backend logic.
- **Rex**: the CLI is resolved from `REX_BIN_DIR`, PATH, or the app bundle.
  `pane read` is `rex capture`; `pane send` types into the block or submits via
  `rex send`/`send-key`. This version of the CLI has no `--submit`, so the
  helper falls back to send + Enter.

## Troubleshooting

```sh
pane list --json           # errors per backend are in .errors
pane status TARGET --json  # id, command, path, alt-screen, copy-mode, self
```

- `pane: refusing to write … own …`: the target is this agent's pane. Pass a
  different target; only use `--force` if the user explicitly asked you to type
  into your own terminal.
- `herdr: no herdr server is running`: start Herdr, or use the tmux/Rex target.
- `tmux: no server running`: the user has no tmux session on this host.
- `rex CLI not found`: set `REX_BIN_DIR` or use the installed Rex app (the
  helper checks the standard bundle paths).
