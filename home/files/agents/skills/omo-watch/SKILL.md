---
name: omo-watch
description: >
  Watch omo terminals hosted by herdr-core (hc) or Rex Terminal, and recover
  one that died, froze, hit a provider/compaction stall, shows a fatal message
  at the prompt, or parks its goal loop with `Goal blocked ... waiting_human`.
  Discovery multiplexes both backends on one host: hc terminals are addressed
  as `tNN`, Rex terminals as `block:<uuid>`. Timer triggers are gated by pane
  context (Now/Next/Thought, scheduled wakes, running DAG waves and monitors)
  so active work is given time before declaring death. Recovery keeps the
  pane's shell alive, kills only the omo process tree, restarts omo with the
  previous thinking level, and submits a mass-ulw handoff prompt naming the
  predecessor's error, session file, and last intention. The skill also
  documents a periodic progress reporter (bash + the backend CLI + jq) so the
  agent can summarize what is moving in chat, because a watcher that only logs
  heartbeats goes silent. For an operator who is away it also defines a
  viewport-based approval proxy: detect `Permission required:`, press
  `Allow once` only while the `→` selection is on it, and hold anything that
  touches another session. Use when asked to babysit, watch, supervise, or
  auto-recover omo, or when a long omo run must survive provider stalls and
  crashes. It also guards tmpfs/RAM and disk pressure, reclaims stale /tmp
  scratch with an age-and-reference check, and reports OOM kills that the
  pane's status cannot show.
argument-hint: "[--backend auto|hc|rex] [--pane ADDR] [--name NAME] [--project DIR] [--launch-pane ADDR=CMD]"
---

# omo-watch

The watcher is a skill, not a system daemon. Run it from this agent as an omp
background service (or a foreground shell) so it lives with the session that
owns it. Runtime state and logs go under `$XDG_RUNTIME_DIR/omo-watch`; nothing
is installed into `~/.local` or systemd.

It reads two terminal backends and multiplexes them on one host:

- **Rex Terminal** — the common case when the user works in the Rex app. Blocks
  are addressed by full `block:<uuid>` IDs and driven through the `rex` CLI.
- **herdr-core** — terminals are addressed as `tNN` and driven through `hc`
  (herdr-core's CLI, not `herdr`'s workspace CLI).

`--backend auto` (the default) watches whatever is available. A Rex-only host
never needs `hc`; a herdr-only host never needs `rex`. Use `--backend rex` or
`--backend hc` only to silence an unwanted source.

## Fast path: arm first, analyze later

Arm detection in about 90 seconds. Everything the first live event can teach
you is learned there, not here.

1. Resolve the pane in the backend the user is actually working in.

   **Rex** (the pane sets `REX_BIN_DIR`; `rex` may not be on `PATH`):

   ```bash
   rex=${OMO_WATCH_REX:-${REX_BIN_DIR:+$REX_BIN_DIR/rex}}
   rex=${rex:-$(command -v rex)}
   "$rex" ls --json                # .sessions[].session_id
   for s in $("$rex" ls --json | jq -r '.sessions[].session_id'); do
     "$rex" block ls -s "$s" --json | jq -r '.blocks[] | [.block_id,.label] | @tsv'
   done
   "$rex" block call -b <block_id> process | jq '.foreground'
   ```

   A block is omo when the foreground's full command line contains `omo-ai`
   and `senpi/dist/bundle/cli.js`. `watch.py` does this check for you; the
   manual command is only to pick a `--pane` fallback. `--pane` needs the
   **full** `block:<uuid>`; a short ID is treated as an hc address.

   **herdr-core**: filter `hc ls --json` by the herdr space (`.where` prefix
   plus the app name; see Field shapes) and keep the address.

2. Operator away? Start the approval detector as a second service: read the
   viewport every ~5s (`hc read <addr>` or `rex capture -b <addr> --trim`),
   notify on `Permission required:` + `Allow once`, one notify per dialog hash
   (see Approval proxy).

3. Start the recovery watcher with `--pane <addr> --project <dir>` when a pane
   must be recovered after its terminal disappears; otherwise start it with no
   args so discovery follows every omo on the machine. Give it a runtime root
   of its own when the default lock is busy (see Run it).

Before step 3 is running, do not read omo's bundle or permission-system
source, inspect `settings.json` or preset names, enumerate `herdr
workspace`/`herdr tab` or Rex windows, read session JSONL or shell history, or
run `--once --dry-run` (that only debugs `watch.py`). The screen is the
contract: the first real dialog defines its own layout, and the detection
strings above are all the watcher needs.

## What it watches

An omo pane is a live terminal on either backend:

- **herdr-core**: `status.app` is `omo` (`status.app` in `hc ls --json`; the
  older `agent` spelling is also accepted). The shell survives when omo exits,
  and the terminal then reports no status.
- **Rex**: the block's foreground command line is omo. Rex has no agent/status
  field, so the watcher derives `working`/`idle` from the visible footer
  (`Working (` / `esc to interrupt`, or goal mode's `Pursuing goal` /
  `tasks on duty` / `goal continues in`) and treats it as a hint, not
  authoritative state. A `Goal blocked … waiting_human` or `Goal stopped`
  footer is idle, so the dedicated human-wait and parked-goal branches handle
  it. The block's fish process survives an omo exit; the block only disappears
  if the user closes it.

Each poll it asks:

- the backend's terminal list (`hc ls --json`; `rex ls --json` then
  `rex block ls -s SESSION --json` per session), filtered by `--name` /
  `--project`, plus any `--pane` fallback address and previously seen
  addresses.
- the foreground pid, cwd, and status (`hc get <addr> --json`;
  `rex block call -b <id> process`, with status from `rex capture`).
- the TUI footer and fatal messages (`hc read <addr> --lines 120`;
  `rex capture -b <id> --trim`, tail 120).

Discovery is dynamic, so a new omo terminal is picked up without restarting
the watcher. The address of a recreated terminal changes; a pane that omo
crashed out of is remembered by address while its shell or block is still
alive, and omo is restarted there. If the whole terminal disappears, the
watcher cannot know where to recreate it; pass `--pane` for the pane that must
be recovered. A closed Rex block is gone for good: there is no shell to type
into, so the watcher drops the target; recreate the block and it is discovered
again under its new ID.

Multiple omos are monitored independently, with per-target timers, recovery
budget, thinking level, and restart command: a recovered target is relaunched
as `cd <its project> && omo --thinking <its footer level>`, so one watcher can
supervise panes from different projects and backends. A custom `--launch` (or
a per-pane `--launch-pane ADDR=CMD`) applies only to panes the caller named
with `--pane`/`--name` and never leaks onto a dynamically discovered pane in
another project. Pane claims
(`$XDG_RUNTIME_DIR/omo-watch/claims/<addr>.claim`, flock) are shared across
runtime roots: a second watcher logs
`watched by another omo-watch (pid N); skipping` and leaves the pane alone, so
start one watcher without `--pane`/`--launch` and it owns every omo on the
machine. Each target also claims a different session file while the project
has more than one; a same-project pair is still ambiguous when files run out,
so give each pane a stable name (`hc run --name`; `rex block rename <id>
<label>`) or use different projects if you need the handoff to name the exact
predecessor session.

## Backends: Rex, herdr-core `hc`, and the herdr 0.9 shim

The watcher resolves each backend independently and can run both at once:

| | Rex Terminal | herdr-core | herdr 0.9 shim |
|---|---|---|---|
| address | `block:<uuid>` | `tNN` | pane id |
| list | `rex ls --json`, then `rex block ls -s SESSION --json` | `hc ls --json` | `herdr pane list` + `process-info` |
| process | `rex block call -b ID process` | `hc get ADDR --json` | same |
| screen | `rex capture -b ID --trim` | `hc read ADDR --lines N` | `herdr pane read` |
| input | `rex send -b ID TEXT` + `rex send-key -b ID enter` | `hc send` / `hc keys` | `herdr pane send-text` / `send-keys` |
| omo identity | foreground command line (`omo-ai` + `senpi/dist/bundle/cli.js`) | `status.app=omo` | foreground argv |
| working/idle | footer heuristic | herdr status | footer heuristic |

Resolution:

- `hc`: `OMO_WATCH_HC`, then `hc` on `PATH`, then `~/.local/bin/hc` (the
  bundled shim). If none exists the backend is skipped.
- `rex`: `OMO_WATCH_REX`, then `$REX_BIN_DIR/rex` (set inside every Rex pane;
  a plain terminal outside Rex does not have it), then `rex` on `PATH`, then
  the macOS default
  `~/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex`.
  If none exists the backend is skipped.

Rex may serve panes on another host (`rex -S`). The watcher reads the local
server only; a remote pane is out of scope. Run a watcher on that host
instead.

The shim delegates to a real hc-protocol CLI found later in `PATH` (`hc`, or
`herdr-core`, which ships the same CLI under its own binary name), so it is
safe on a host that has both. herdr 0.9 does not list omo as an agent kind, so
the shim attributes a pane to omo from the foreground argv and derives
`working`/`idle` from the visible footer. Treat stall decisions on herdr 0.9
and Rex hosts as heuristic; the session file's growth and CPU are the real
progress signals. The shim prefers the `senpi/dist/bundle/cli.js` process over
plugin helper processes such as the ast-grep MCP, so recovery kills the engine
rather than a helper. Rex reports only `argv0`/`path`/`script`, not argv, so
the watcher reads `ps -p <pid> -o command=` to see omo's `--extension` argument.
On macOS there is no `/proc`; the watcher falls back to `ps -axo` for the
process tree and `kill(pid, 0)` for liveness.

Smoke-test without killing anything:

```bash
python3 ~/.agents/skills/omo-watch/watch.py --once --dry-run --backend rex
python3 ~/.agents/skills/omo-watch/watch.py --once --dry-run --backend hc
```

## Field shapes (do not rediscover)

`hc ls --json` and `hc get <addr> --json` do not share a shape, and getting
this wrong costs a watcher restart:

- `hc ls --json`: `.status` is a string (`"working"`), `.agent` names the app,
  `.where` is `"<space> / <tab>"`, `.labels["herdr.space"]` is the space id.
- `hc get <addr> --json`: `.status` is `{"app":"omo","state":"working"}`,
  `.foreground.pid` and `.foreground.cwd` are the live process.
- A space filter is a `.where` prefix match. Never enumerate `herdr workspace`
  or `herdr tab` to find a monitored pane.

Rex has its own shapes:

- `rex ls --json`: `.sessions[].session_id` and `.label`.
- `rex block ls --json` **requires a session** (`-s SESSION`), even with
  `--all`; it returns `.blocks[]` with `block_id`, `label`, `flavor`,
  `window_id`, `creator_name`, `placement`.
- `rex block call -b ID process`: `.foreground.{pid,name,path,script,cwd}` and
  `.ancestors[]`; no `argv`, so use `ps` for the full command line.
- `rex capture -b ID --trim`: plain text of the screen plus scrollback. There
  is no visible-only flag; take the tail (`tail -n 120`) as the viewport.
- `rex send` types text exactly and adds no newline; `rex send-key enter`
  submits it. `rex send-key ctrl+c` interrupts.

## Detection

| Signal | Trigger |
|---|---|
| omo foreground gone, shell remains | `--absent-grace` seconds (default 30) |
| `status=working` with no progress | `--stall` seconds (default 900) |
| fatal provider/compaction text at the prompt, in either state | persists `--fatal-grace` seconds (default 300) |
| `Working (Ns` visible while status is not working | persists `--frozen-grace` seconds (default 600) |
| `Goal blocked: … waiting_human` in the footer | persists `--blocked-grace` seconds (default 600) |

On Rex, `status` is derived from the same footer text, so the
`frozen-working` trigger (a `Working (Ns` timer with a non-working status)
cannot fire by construction; `no-progress` still does, because `last_progress`
comes from the session file and CPU, not the footer. Rex exposes no turn
number, so trigger evidence reports `turn: null`. The detection strings, the
human-wait guards, and the parked-goal guard are otherwise identical on both
backends.

The fatal line is scanned **while `status=working` too**. A dead provider does
not idle the process: the retry loop keeps root CPU above `--busy-pct`, so
`last_progress` keeps refreshing, `--stall` never arms, and a scan that only
ran for non-working states would never see the failure. When the same fatal
line is already visible twice, the trigger skips the context gate: a scheduled
wake cannot revive a provider that dropped two identical requests.

A visible `Permission required:` dialog or `Question pending (N unanswered)`
is user-wait, not a death signal: timers must not count it as a stall, recovery
must never touch it, and the watcher logs `WAIT <pane>` once per wait.

A parked goal, `Goal stopped: no progress`, is logged once as
`DEFER <pane> goal-stop` and never recovered here: the goal wakes on its own
backstop, and a handoff would discard live context. Escalate it in chat instead.

Progress is the captured session JSONL's size/mtime plus CPU of the omo
process tree (streaming model or a tool build). The herdr turn number (hc
only) is reported in the trigger evidence but is not a progress signal. TUI
animation alone must not count: root CPU below 2% and no log growth is not
progress. CPU above the threshold is a weak signal on its own: a retrying
provider client also spends CPU, which is why the fatal scan does not depend
on it.

## Context gate

A fired timer does not recover immediately. The watcher reads the last 80 pane
lines, including `Now:`, `Next:`, `Thought:`, the footer, and the background
work panel, then decides whether to defer or recover:

- **defer** when the pane names a future wake (`Stall backstop ready …`,
  `goal continues in …`, `Cache-warm wait` with a wake source), shows active
  work (compaction, a running DAG wave or subagent, a `mon_` monitor, a CI/PR
  watch), shows a `Permission required:` dialog (a human wait, never a
  recovery), or CPU/session progress happened within `--context-grace`
  (default 180s)
- **recover** when none of those hold

Each deferral is logged as
`DEFER <pane> <mode>: <reason> | now=…; next=…; recheck in Ns`, at most once
per 10 minutes per (mode, reason): progress re-arms the gate every poll, so the
same deferral would otherwise log every 15s and get the notify regex disabled.
Every trigger mode gets `--context-max-defers` deferrals (default 3) per
progress episode — a new progress sample resets the counters — and a single
deferral is capped at `--context-max-wait` (default 1800s). A `Goal achieved`
footer defers only while the pane is idle and nothing progressed for
`--context-grace`: a finished session has nothing to hand off, but the same
lane often starts the next goal without clearing the footer (observed as
`Goal achieved (9h 6m)` while a new 0.9.0 run was working), and that stale
footer must not block recovery.

This is local reasoning over the TUI and session signals, not a model call: a
watchdog must keep working while the provider path it watches is stalled. The
intent lines, wake time, and active work are copied into the trigger evidence
and the handoff prompt, so the successor knows what the predecessor was doing.

## Approval proxy (operator away)

When the operator leaves and asks for approvals to be proxied, run a second
background service next to the recovery watcher. It is a string detector, not
a model: poll the **viewport** every ~5s and emit one notify line when the text
contains both `Permission required:` and `Allow once`. Hash the dialog block so
one dialog notifies once, and reset the hash when those strings disappear.

- herdr-core: `hc read <addr>` without `--lines`.
- Rex: `rex capture -b <addr> --trim | tail -n 40`. `capture` includes
  scrollback, so keep the tail, not the whole file; history still holds dialogs
  that were already answered.

The dialog is a TUI select: title `Permission required: <permission>`, body
`Description:` / `Command:` / `File:` / `Path:` / `Directory:`, options in
order `Allow once`, `Allow always`, [`Allow <tool> on <origin> always in this
project`], `Deny`, `Deny with feedback`. The selected row is prefixed `→ `,
and the default selection is `Allow once`, so approval is one `enter`
(`hc keys <addr> enter`; `rex send-key -b <addr> enter`).

Invariants:

- Read the dialog before pressing anything. Press `enter` only while the
  viewport shows `→ Allow once`; re-read after the keypress.
- Reply per request, not per notification: a second dialog after a fast
  answer is a new hash.
- Approval never substitutes for recovery. A dialog is a human wait; if the
  operator is unreachable, report it instead of guessing.

Standing policy unless the operator overrides:

| Request | Action |
|---|---|
| `read`/`list`/`glob`/`grep`, `websearch`/`codesearch` | `Allow once` |
| `edit`/`bash` inside the watched project or its `/tmp` workdir | `Allow once` |
| read-only device probes (ssh, EDID, ddcutil, package metadata) | `Allow once` |
| any other pane or process (`hc`, `herdr`, `rex`, `kill`, `pkill`) | hold and report |
| another project's worktree, another session's `~/.omo` data, global config or services | hold and report |

The default permission preset is `full-access`, so a healthy session usually
shows no dialog at all. Do not audit the preset or read omo's permission
source to predict prompts; the screen is the contract.

## Known provider issues

### Sakura AI: compaction stalls

With `sakura` as the LLM provider (observed with `preview/GLM-5.3-Flash`),
context compaction often hangs without any provider events:

- `Compaction rejected: compaction generator failed: Summarization stream
  stalled: no provider events for 300000ms; treating the request as dead`
- `Provider stream start timed out after 300000ms`
- followed by `System operation aborted`, then another
  `Compacting context...` retry

### Sakura AI: request accepted, no response (mid-turn)

A separate symptom, seen without compaction at 67% context: the provider
accepts the request and never starts the stream. omo shows it at the prompt as

- `The provider for sakura/preview/GLM-5.3-Flash accepted the request but
  never started sending a response within 5m, so the request was cancelled.`
- with `provider_error kind=stall` in the session JSONL at
  `"error":"Provider stream start timed out after 300000ms"`

The request retries about every 5 minutes, and the process keeps 6% CPU while
doing so, so the TUI still reports `working`: a CPU-based stall timer never
fires. Observed once as five consecutive cancellations over 24 minutes; the
session file stopped growing after the second one. `omo --thinking max` at 67%
context did not recover by waiting; a forced handoff fixed it and the
successor resumed from the handoff prompt.

Operational guidance: once the same session logs a compaction stall twice,
prefer an explicit forced handoff (`--force --pane <addr>`) over waiting for
`--stall`. A fresh session starts well below the compaction threshold, and the
handoff prompt already carries the predecessor's session path so the successor
can read only the last todo and `git status/diff`. Recording the exact error
lines above in the handoff makes the successor avoid re-entering the same
compaction attempt.

## Recovery

1. Capture the pane tail, session path, last event, and recent error lines.
2. Verify the launch target: a `cd` path in `--launch` must exist, and for an
   absent omo the foreground is re-checked so an omo the operator just started
   is not killed. After the TUI returns, the new omo's cwd must match the launch
   `cd` target (or the target project); otherwise the handoff is aborted instead
   of being typed into a different workspace.
3. Write the evidence and prompt to
   `$XDG_RUNTIME_DIR/omo-watch/handoffs/handoff-*.md`.
4. SIGTERM then SIGKILL the foreground omo process tree. The pane's fish
   process is not a descendant and survives. In Rex this is the block's `fish`
   ancestor; `rex block call -b <id> process` reports the same pid the watcher
   kills.
5. Wait for the shell and start the target's launch command: by default
   `cd <project> && omo --thinking <level>`, where the level comes from the
   footer in the pane tail, else the last level captured while that omo was
   alive, else plain `omo`. A custom `--launch` is used as-is for the panes
   named by `--pane`/`--name`; `--launch-pane ADDR=CMD` overrides one address.
   Wait for the TUI, and submit (herdr: `hc send`; Rex: `rex send` then
   `rex send-key enter`):

   ```text
   mass ulw で作業を引き継いでください。前任者は以下のエラーで停止していました
   <error>
   - 検出: ...
   - 端末/旧PID: ...
   - 旧セッション: ...
   - 最後のイベント: ...
   - 作業ディレクトリ: ...
   - 詳細ログ: ...
   ```

6. Verify the prompt is visible and the new turn is working. Recovery is
   capped at `--max-recoveries` per target per hour.

If the Rex **block** itself was closed, there is nothing to recover into: no
shell remains, and the watcher has no API target to recreate the block in the
right window. The target is dropped (`target gone`); recreate the block (or
let the user do it) and the watcher discovers the new `block:<uuid>`.

Rex `send` delivers raw bytes: a newline is `LF`, not an Enter key. A TUI may
insert it into the prompt or submit at it depending on version, so `watch.py`
flattens the handoff prompt to one line for Rex and submits it with a single
`rex send-key enter`. The handoff file on disk keeps the readable multi-line
form. Do not hand-type a multi-line fork of the prompt into a Rex pane and
assume it is one submission.

### Adoption guard

If the foreground pid and session file change without a `TRIGGER`/`RECOVER`
line, the pane was restarted by something else (herdr keep, `hc run`, `rex
run`, or the operator typing `omo`). Adopt the new session and do not hand
off. Before any forced handoff, check the backend's process record (`hc get`
status/turn; `rex block call -b <id> process`) and the new session's first
user message: a fresh session that already has user input or is running
belongs to the operator, not to a corpse.

## Run it

Dry run only while changing `watch.py`: it rehearses recovery, and is not a
prerequisite for watching.

```bash
# Rex: choose .blocks[].block_id from `rex block ls -s SESSION --json`
rex_pane='block:<uuid>'
# herdr-core: choose .terminals[].address from `hc ls --json`
hc_pane='<hc-address>'

python3 ~/.agents/skills/omo-watch/watch.py --pane "$rex_pane" --once --dry-run
python3 ~/.agents/skills/omo-watch/watch.py --pane "$hc_pane" --once --dry-run
python3 ~/.agents/skills/omo-watch/watch.py --once --dry-run   # discover all omos, both backends
```

As an omp background service (this is the normal mode):

```bash
# bash tool: name=omo-watch, pty=false, ready log="watchdog start",
# notify regex="TRIGGER|DEFER|RECOVER|recover error"
python3 ~/.agents/skills/omo-watch/watch.py --poll 15 --stall 900 --blocked-grace 600
```

The startup line names the resolved backend:
`watchdog start: backend=auto hc=on rex=/…/rex …`. `hc=off` or `rex=off` means
that CLI was not found (see Backends for resolution order); a Rex-only host is
fully supported with `hc=off`.

One watcher per runtime root: the default root's `lock` is single-owner. When
another pane's watcher already holds it, give this pane its own root
(`OMO_WATCH_RUNTIME=$XDG_RUNTIME_DIR/omo-watch-<addr>`); claims stay shared in
`.../omo-watch/claims`, so the split cannot double-recover a pane.

No `--pane` and no `--launch`: discovery follows every live omo, and each
recovery restarts in that pane's own project. Add `--pane "$pane"` only when a
terminal must be recreated after it disappears; a custom `--launch` belongs
with it. Use `--backend rex` (or `hc`) only when one source is noisy; the
default watches both.

Useful flags: `--backend`, `--name`, `--project`, `--launch`, `--launch-pane`,
`--force`, `--once`,
`--dry-run`, `--poll`, `--stall`, `--absent-grace`, `--fatal-grace`,
`--frozen-grace`, `--blocked-grace`, `--context-grace`,
`--context-max-wait`, `--context-max-defers`, `--busy-pct`,
`--max-recoveries`, `--ready-timeout`.

`--force` needs `--pane` or `--name` and touches only those targets (the
intersection when both are given); it never recovers every discovered omo.
Add `--once` for a one-shot forced handoff, otherwise the normal watch loop
continues after it. `--dry-run` writes the handoff and logs the launch it
would use without killing or sending.

## Periodic reporting

A watcher that only writes heartbeats to `watch.log` leaves the chat silent for
hours. The owning agent reports progress, but the notification layer disables
`notify` for a job that matches too often — so emit on change and cap the
cadence instead of printing unconditionally every 10 minutes. Run this snippet
as a second background service:

```bash
# bash tool: name=omo-report, pty=false, ready log="REPORT ", notify regex="REPORT "
addr=<pane address>          # tNN (hc) or block:<uuid> (Rex)
rex=${OMO_WATCH_REX:-${REX_BIN_DIR:+$REX_BIN_DIR/rex}}
rex=${rex:-$(command -v rex)}
sess_dir=~/.omo/agent/sessions/--<project path with / as ->--
prev_size= last_emit=0 last_sig= last_st=
FLOOR=300        # seconds between transition-driven reports
ACTIVE_GAP=1200  # progress summary while the session grows
IDLE_GAP=1800    # liveness line when nothing changes
while :; do
  now=$(date +%s)
  if [[ $addr == block:* ]]; then
    tail=$("$rex" capture -b "$addr" --trim | tail -n 40)
    if printf '%s\n' "$tail" | grep -qE 'Working \(|esc to interrupt'; then
      st=working
    else
      st=idle
    fi
  else
    st=$(hc get "$addr" --json | jq -r 'if (.status|type)=="string" then .status else (.status.state // "?") end')
    tail=$(hc read "$addr" --lines 40)
  fi
  ctx=$(printf '%s\n' "$tail" | grep -oE '[0-9]+K/1M \([0-9.]+%\)' | tail -1)
  dag=$(printf '%s\n' "$tail" | grep -oE '[0-9]+/[0-9]+ done, *[0-9]+ running' | tail -1)
  act=$(printf '%s\n' "$tail" | grep -E '^ *▶ ' | tail -1 | sed -E 's/^ *▶ ([^ ]+).*/\1/')
  goal=$(printf '%s\n' "$tail" | grep -oE 'goal continues in [0-9]+m? ?[0-9]*s?' | tail -1)
  sess_file=$(ls -t "$sess_dir"/*.jsonl | head -1)
  sess=$(stat -f %z "$sess_file" 2>/dev/null || stat -c %s "$sess_file")
  grow=0; [ -n "$prev_size" ] && grow=$((sess - prev_size)); prev_size=$sess
  sig="$st|$dag|$act"; emit=0
  if [ "$st" = idle ] && [ "$last_st" = working ]; then emit=1; fi
  last_st=$st
  if [ "$sig" != "$last_sig" ] && [ $((now - last_emit)) -ge $FLOOR ]; then emit=1; fi
  if [ "$grow" -ne 0 ] && [ $((now - last_emit)) -ge $ACTIVE_GAP ]; then emit=1; fi
  if [ $((now - last_emit)) -ge $IDLE_GAP ]; then emit=1; fi
  if [ $emit -eq 1 ]; then
    printf 'REPORT %s | state=%s | ctx=%s | dag=%s | active=%s | %s | session=%+dB\n' \
      "$(date +%H:%M)" "$st" "$ctx" "$dag" "$act" "$goal" "$grow"
    last_emit=$now; last_sig=$sig
  fi
  sleep 60
done
```

Each line is delivered by the notify regex; post a short chat summary from it,
adding `Now:`/`Next:` or the watcher's last log line when they matter. Report
`TRIGGER`/`DEFER`/`RECOVER` immediately instead of waiting for the next tick,
and keep the progress gap at or below `--stall` (900s) so a stall is visible in
chat while it matters. Bash + the backend CLI + `jq` are enough: the pane text
and the process record are the whole interface, so extra fields or filters stay
a one-line edit. On Rex the state is the same footer heuristic the watcher
uses, so treat a `working` report as a hint until the session file grows.

## Resource guard: tmpfs, OOM, and disk

`/tmp` and `/run/user/<uid>` are tmpfs: every byte written there is RAM,
not disk. An omo run whose children build trees under `/tmp` can push the
host into the OOM killer while the pane still reports `working`, so treat
resource pressure as a loop of its own, not as a recovery trigger.

### Evidence that survives a kill

- A cgroup kill appears in the user journal as
  `Failed with result 'oom-kill'` on a `senpi-host-*.scope` line.
- `/proc/vmstat`'s `oom_kill` counter can stay `0` for those kills; do not
  use it as the detector.
- `df -h /tmp` separates the two problems: a large `/tmp` with a healthy
  `/` is RAM pressure, and that pressure decides which process dies next.

Detect incrementally, keep the last matched line, and alert only when the
line changes:

```bash
journalctl --since '-10 min' -q --no-pager \
  | rg -i 'oom-kill|Out of memory|Killed process' | tail -1
```

### Thresholds

Poll every 120s and emit once per state transition (ok → warn → crit), with
the top three RSS processes in the alert. Percentages miss a small file that
is huge in RAM, so cap tmpfs absolutely as well:

| Signal | warn | crit |
|---|---|---|
| `MemAvailable` | < 3000 MB | < 1500 MB |
| swap used | >= 70% | >= 85% |
| `/tmp` used | >= 6 GB | >= 10 GB |
| `/run/user/<uid>` used | >= 2 GB | >= 2.8 GB |
| any watched fs | >= 85% | >= 90% |

### Reclaim classes

`resguard.sh` in this skill directory deletes only the classes below, after
the stated age floor, and never `$R/tmp` (live run roots) or another
project's tree:

| Candidate | Floor | Safety |
|---|---|---|
| `/tmp/<dir>` scratch, not dot-prefixed and not a runtime/cache path | 1h | no process cwd inside (`readlink /proc/*/cwd`), `fuser -s` clean, >= 1 MiB |
| names matching `*exp*`, `*chaos*`, `*evidence*`, `*probe*` | 12h | same checks; these may hold measurement evidence |
| `.…-00000000.bun-chrome`, `.org.chromium.*`, `.com.google.Chrome.*` | 15m | `fuser -s` clean; a leaked browser profile is ~150 MB |
| `/tmp/tmp.??????????`, `omp-sshots-*`, `omowright-*` | 1h | `fuser -s` clean |

Log every removal with its size. Emit one `CLEAN reclaimed NM /tmp` line
only when a pass frees >= 300 MB, or the notify regex gets disabled; rotate
the guard log near 1 MB and `watch.log` near 5 MB. Start it as its own
service:

```bash
# bash tool: name=omo-resguard, pty=false, ready log="resguard start",
# notify regex="ALERT |CLEAN reclaimed"
exec bash ~/.agents/skills/omo-watch/resguard.sh
```

The first pass runs immediately on start, which is the self-test hook:
create an old, unreferenced directory, restart the service, and confirm
both the `rm` line and the removed path.

```bash
mkdir -p /tmp/resguard-selftest
head -c 3000000 /dev/zero > /tmp/resguard-selftest/blob
touch -d '3 hours ago' /tmp/resguard-selftest /tmp/resguard-selftest/blob
# restart, then: rg resguard-selftest "$R/resguard.log"
```

### Tell the watched omo, then measure

A cleanup loop cannot stop the producer. Submit one line to the pane
(`hc send`/`rex send`, then enter) that names the rule, the replacement
path, and the propagation requirement:

- scratch belongs in the project's `.work/scratch/<node>/` on disk and is
  removed when the node finishes; `/tmp` and `/run/user/<uid>` are banned;
- child prompts and plan files must carry the same constraint — a running
  child needs a steer, an unstarted one a definition amend;
- the pane deletes its own finished-wave scratch and reports `df -h /tmp`.

Then measure, do not trust the reply: file mtimes, `df -h /tmp`, and a
sample of the new scratch paths. A child that answers "I created no
scratch" is checked against the filesystem, not the sentence.

`session=+0B` in a report is not a stall while a child node works: the
orchestrator's session file does not grow during a child turn. Use the
child's fresh artifacts and CPU as the progress signal, and emit the
`working` → `idle` transition outside the cadence floor — a completed goal
parks the pane at the prompt, which is exactly when supervision is needed.

## Operate

- State root: `$XDG_RUNTIME_DIR/omo-watch` (`OMO_WATCH_RUNTIME` overrides
  it). It must be owned by your uid; the watcher refuses to start otherwise.
- `hc` is resolved from `OMO_WATCH_HC`, `PATH`, then `~/.local/bin/hc`; `rex`
  from `OMO_WATCH_REX`, `$REX_BIN_DIR/rex`, `PATH`, then the macOS app bundle.
  A missing CLI disables only its backend.
- Locks: `lock` for a real run, `lock-dry` for `--dry-run`, so a rehearsal
  never blocks the service (or vice versa). The lock file records the pid.
- Claims: `.../omo-watch/claims/<addr>.claim` is flocked per pane and lives
  outside `OMO_WATCH_RUNTIME`, so split runtime roots still cannot
  double-recover one terminal. Rex block IDs contain `:`, which is a valid
  filename character on macOS and Linux.
- Log: `.../watch.log` (heartbeat every 10 minutes).
- Pause recovery but keep polling: `touch .../paused`; remove the file to
  resume. Every target is re-armed on resume, so a long pause cannot look
  like a stall or a crash.
- Force a handoff now: `--force --pane <addr>` or `--force --name <name>`
  (omit `--dry-run` to act).
- No test suite ships with the skill: after changing `watch.py`, verify with
  `--once --dry-run --backend rex` and `--backend hc` plus a live `--once`
  probe instead of unit tests.
- The service dies with the owning omp session. That is deliberate: the
  watcher is the agent's job, not a machine-wide daemon. Restart it from the
  skill when a new session takes over.
