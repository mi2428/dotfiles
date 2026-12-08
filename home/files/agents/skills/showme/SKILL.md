---
name: showme
description: Explains the current topic for /showme or an explicit HTML, rich-report, or browser-view request. Uses terminal ASCII by default. Builds and opens an HTML artifact when the user asks for HTML or a rich page, splitting right inside Herdr. Saves every result to ~/brain when that vault exists. Never use for plain-text-only requests; use ascii-explain instead.
---

# Showme

Produce one answer in the right medium, open HTML reports where the user can see them, and leave a durable Obsidian note.

## Hard requirements

- Treat any explicit request for HTML, a report, a rich page, or a browser view as HTML mode.
- In HTML mode, create the artifact and open it in terminal-browser.
- Never replace an HTML request with a terminal-only explanation, a file path, or a promise to build it later.
- Inside the `herdr` CLI (`HERDR_ENV=1` or `HERDR_PANE_ID` set), open the HTML artifact in a new right pane.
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
When `$HOME/brain` exists, write the page to `$HOME/brain/00 Inbox/showme-<slug>.html`.
Otherwise write it under `${TMPDIR:-/tmp}/showme-<slug>.html`.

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

## Open the HTML artifact

Always open the artifact beside the conversation.
Do not focus the new pane and do not send raw keys to it.

### Outside Herdr

```bash
terminal-browser open "/absolute/path/to/showme-topic.html" --split right
```

Verify the result with `terminal-browser ls --all --json`.
Inspect the page with explicit `--browser` and `--tab` selectors and `terminal-browser action` when practical.

### Inside the herdr CLI

Use this branch only when `HERDR_ENV=1` or `HERDR_PANE_ID` is set.

```bash
artifact="/absolute/path/to/showme-topic.html"
result="$(herdr pane split --current --direction right --ratio 0.5 --no-focus)"
browser_pane="$(printf '%s\n' "$result" | jq -r '.result.pane.pane_id')"
herdr pane run "$browser_pane" "terminal-browser open \"$artifact\""
```

Verify the pane with `herdr pane get "$browser_pane"`.
Its terminal title should start with `terminal-browser:`.
Do not call `terminal-browser ls` from the OpenCode pane; it has the same terminal-title discovery limitation as `--split`.

If `terminal-browser` is unavailable or the pane cannot be created, report the limitation, keep the artifact and the Obsidian note, and provide a short inline summary.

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
- In HTML mode, include the key findings and a relative link to `showme-<slug>.html`.
- Add a `## Sources` section with `file:line` references or the conversation facts used.
- Do not include transcripts, tool logs, hidden reasoning, or the `/showme` invocation.

## Finish

Check every applicable box before replying:
- [ ] The mode matches the request.
- [ ] An HTML request produced an opened artifact.
- [ ] A Herdr HTML request opened in a right pane.
- [ ] The Obsidian note exists when `$HOME/brain` exists.
- [ ] The reply names the note path and, in HTML mode, the artifact path.

Reply in at most four lines.
Do not send the final message while an applicable box is unchecked.
