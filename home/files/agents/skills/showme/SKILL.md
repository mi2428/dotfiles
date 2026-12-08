---
name: showme
description: Explains the current topic for /showme or an explicit HTML, rich-report, or browser-view request. Uses terminal ASCII by default. Builds an ephemeral HTML artifact only when the user asks for HTML or a rich page, opens it beside the conversation, and detects the Herdr app and the Herdr 0.9 TUI separately. Saves the durable findings to ~/brain when that vault exists, never the HTML file. Never use for plain-text-only requests; use ascii-explain instead.
---

# Showme

Produce one answer in the right medium, open HTML reports where the user can see them, and leave a durable Obsidian note.

## Hard requirements

- Treat any explicit request for HTML, a report, a rich page, or a browser view as HTML mode.
- In HTML mode, create the artifact and open it in terminal-browser.
- Never replace an HTML request with a terminal-only explanation, a file path, or a promise to build it later.
- In the Herdr app (`HC_TERMINAL_ID` set), split the calling pane with `herdr-app do pane.split` and start terminal-browser inside the new pane.
- In the Herdr 0.9 TUI (`HERDR_ENV=1` or `HERDR_PANE_ID` set), split with `herdr pane split` and start terminal-browser inside the new pane.
- If `$HOME/brain` exists, write or update the Obsidian note before you reply.
- If a required tool fails, still write the note and report the exact failure.
- Do not install dependencies to satisfy this skill.

## Choose the mode

| Request | Mode |
|---|---|
| `/showme`, `説明して`, `図解して`, another plain explanation | Terminal ASCII |
| `HTMLで`, `HTMLレポート`, `リッチに`, `リッチなレポート`, `レポートにして`, `ブラウザで見せて` | HTML artifact |

`リッチに` alone selects HTML mode.
Do not infer HTML mode from a topic that merely feels visual.
Do not ask which mode to use when one of the triggers is present.

## Terminal ASCII mode

Read the relevant code first.
Every node, edge, and label must come from the source or the conversation; never invent names.

Emit terminal text only.
Do not emit HTML, SVG, mermaid, images, ANSI color, or a browser pane.
Draw boxes and connectors with Unicode box-drawing characters (`┌ ─ ┐ │ └ ┘ ┬ ┴ ├ ┤ ┼`) so lines join seamlessly.

Align by display width: box-drawing and ASCII are one cell, CJK is two cells.
Pad content accordingly and keep junction marks (`┬ ┴ ┼`) on pure box-drawing lines.

Target 80 columns.
When `COLUMNS` is set, use `min(COLUMNS - 4, 100)`.

Start with a one-line title.
Put the diagram in a fenced `text` block.
Add at most three bullets for behaviour the diagram cannot show.
Never repeat the diagram in prose.

Choose the clearest form:
1. Call tree for runtime nesting and call order.
2. Data flow for values, transforms, and their boundaries.
3. State machine for states, transitions, and guards.
4. Indented outline for ownership, layers, or files.
5. Sequence for time-ordered interaction between two or three actors.
6. Diff-style when what changes is the point.

Keep one idea per diagram.
Stay within 24 lines and 15 nodes; collapse leaves as `... (N more)` and continue in a second diagram.

## HTML artifact mode

The page is the report.
Do not paste its body into chat and do not end with terminal prose instead of the artifact.

Pick a stable kebab-case slug from the topic.
Always write the page to `${TMPDIR:-/tmp}/showme-<slug>.html`.
Never write the HTML artifact into `$HOME/brain`: the page is ephemeral, and the Obsidian note is the durable record.

Use semantic HTML, inline CSS, and SVG where useful.
Do not add dependencies, load remote scripts, or use external assets unless the user explicitly asks.
Use real labels and data from the conversation.
Give the page clear visual hierarchy, high contrast, responsive layout, and useful detail rather than a prose document placed in cards.
Avoid animation unless motion is the topic.

### Theme

Match the workspace theme.
Read `DOTFILES_CATPPUCCIN_FLAVOUR` and accept `latte`, `frappe`, `macchiato`, or `mocha`.
When it is unset or invalid, use `mocha`.
Latte workspaces (`omp++ --light`, `omo --light`, and any pane started with a Latte terminal) export `latte`.
Never hardcode Mocha.
For `latte`, do not declare `color-scheme: dark`.

Apply the palette to the background, text, borders, code blocks, and diagrams.
Keep contrast at least 4.5:1.
Do not use `prefers-color-scheme` media queries; the flavour is fixed by the workspace, not by the viewer's OS.

Core palette:

| role | latte | frappe | macchiato | mocha |
|---|---|---|---|---|
| base | #eff1f5 | #303446 | #24273a | #1e1e2e |
| mantle | #e6e9ef | #292c3c | #1e2030 | #181825 |
| crust | #dce0e8 | #232634 | #181926 | #11111b |
| text | #4c4f69 | #c6d0f5 | #cad3f5 | #cdd6f4 |
| subtext0 | #6c6f85 | #a5adce | #a5adcb | #a6adc8 |
| surface0 | #ccd0da | #414559 | #363a4f | #313244 |
| surface1 | #bcc0cc | #51576d | #494d64 | #45475a |
| overlay0 | #9ca0b0 | #737994 | #6e738d | #6c7086 |

Accent palette:

| accent | latte | frappe | macchiato | mocha |
|---|---|---|---|---|
| red | #d20f39 | #e78284 | #ed8796 | #f38ba8 |
| peach | #fe640b | #ef9f76 | #f5a97f | #fab387 |
| yellow | #df8e1d | #e5c890 | #eed49f | #f9e2af |
| green | #40a02b | #a6d189 | #a6da95 | #a6e3a1 |
| teal | #179299 | #81c8be | #8bd5ca | #94e2d5 |
| sky | #04a5e5 | #99d1db | #91d7e3 | #89dceb |
| blue | #1e66f5 | #8caaee | #8aadf4 | #89b4fa |
| lavender | #7287fd | #babbf1 | #b7bdf8 | #b4befe |
| mauve | #8839ef | #ca9ee6 | #c6a0f6 | #cba6f7 |
| pink | #ea76cb | #f4b8e4 | #f5bde6 | #f5c2e7 |

## Which Herdr?

Herdr names two unrelated programs. Check the environment before splitting; their CLIs are not interchangeable.

| Environment | Marker | Pane control | terminal-browser |
|---|---|---|---|
| Herdr app (herdr-core) | `HC_TERMINAL_ID` | `herdr-app`, `hc` | No herdr-core adapter: `terminal-browser --split` fails. Split with `herdr-app`, then start it inside the new pane. |
| Herdr 0.9 TUI | `HERDR_ENV=1` or `HERDR_PANE_ID` | `herdr` | Native `HERDR_PANE_ID` adapter. |
| Other terminal | none of the above | host terminal CLI | Use `terminal-browser --split`; it detects Ghostty, Rex, tmux, and the rest. |

The Herdr app does not set `HERDR_ENV` or `HERDR_PANE_ID`; it sets `HC_TERMINAL_ID`.
Running `herdr pane ...` from the Herdr app addresses the 0.9 server (or nothing), not the app.
Running `herdr-app ...` from the Herdr 0.9 TUI likewise does not control that TUI.

## Open the HTML artifact

Open the artifact in a new right pane beside the conversation.
Do not send raw keys to it.
Do not focus it when the API offers a no-focus choice.

### Herdr app (`HC_TERMINAL_ID` set)

Use this branch when `HC_TERMINAL_ID` is set; a process tree under `herdr-core` also identifies the Herdr app when the variable is missing.

```bash
artifact="${TMPDIR:-/tmp}/showme-topic.html"
pane="$(herdr-app ls | jq -r --arg t "$HC_TERMINAL_ID" '.spaces[].tabs[].terminals[] | select(.terminal == $t) | .pane')"
test -n "$pane"
herdr-app do pane.split --direction right --pane "$pane" \
  --argv "$(jq -cn --arg a "$artifact" '["terminal-browser","open",$a]')"
```

Confirm the new pane with `herdr-app ls`; the calling pane must stay unchanged.
Do not add `--split` to terminal-browser here: it has no herdr-core adapter and only knows how to take over the pane it is started in.

### Herdr 0.9 TUI (`HERDR_ENV=1` or `HERDR_PANE_ID` set)

```bash
artifact="${TMPDIR:-/tmp}/showme-topic.html"
result="$(herdr pane split --current --direction right --ratio 0.5 --no-focus)"
browser_pane="$(printf '%s\n' "$result" | jq -r '.result.pane.pane_id')"
herdr pane run "$browser_pane" "terminal-browser open \"$artifact\""
```

Verify the pane with `herdr pane get "$browser_pane"`.
Its terminal title should start with `terminal-browser:`.
Do not call `terminal-browser ls` from the OpenCode pane; it has the same terminal-title discovery limitation as `--split`.

### Other terminals

```bash
terminal-browser open "${TMPDIR:-/tmp}/showme-topic.html" --split right
```

Verify the result with `terminal-browser ls --all --json`.
Inspect the page with explicit `--browser` and `--tab` selectors and `terminal-browser action` when practical.
If terminal-browser reports an unrecognized terminal, open the page in the system browser (`open "<artifact>"` on macOS, `xdg-open "<artifact>"` elsewhere) and say that it is not in a pane.

If `terminal-browser` is unavailable or no pane can be created, report the limitation, keep the artifact and the Obsidian note, and provide a short inline summary.

## Obsidian note

Run `test -d "$HOME/brain"`.
Skip this section only when that check fails.

Write or update `$HOME/brain/00 Inbox/showme-<slug>.md`.
Reuse the same slug and update the same note when the topic repeats; do not create a second note for the same topic.
Do not create `$HOME/brain`.
Create `$HOME/brain/00 Inbox` when the vault exists but the folder does not.

Use this frontmatter:

```markdown
---
type: showme
status: done
tags: [showme, <topic>]
created: YYYY-MM-DD
updated: YYYY-MM-DD
---
```

Use at most five tags.
Set `updated` to today on every write.
Keep the original `created` date when updating an existing note.

The note must stand alone:
- Start with a descriptive title.
- Add a factual one-to-three sentence summary.
- In terminal mode, include the final diagram and its bullets.
- In HTML mode, include the key findings and sources. Do not copy the page, embed it, or link to the temporary artifact; this note is the durable record.
- Add a `## Sources` section with `file:line` references or the conversation facts used.
- Do not include transcripts, tool logs, hidden reasoning, or the `/showme` invocation.

## Finish

Check every applicable box before replying:
- [ ] The mode matches the request.
- [ ] An HTML request produced an opened artifact.
- [ ] A Herdr app HTML request split the calling pane and started terminal-browser inside it.
- [ ] A Herdr 0.9 TUI HTML request used `herdr pane split`.
- [ ] No HTML artifact was written under `$HOME/brain`.
- [ ] The Obsidian note exists when `$HOME/brain` exists.
- [ ] The reply names the note path and, in HTML mode, the artifact path.

Reply in at most four lines.
Do not send the final message while an applicable box is unchecked.
