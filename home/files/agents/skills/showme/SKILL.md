---
name: showme
description: Explains the current topic from /showme or an explicit rich/HTML/browser request. Answers in terminal ASCII by default and creates an HTML artifact only when the user explicitly asks for an HTML report, a rich page, or a browser view. Never use for near-miss commands or plain-text-only requests; use ascii-explain instead.
---

# Showme

Explain the current topic. Default to a terminal ASCII answer; build an HTML
artifact only when the request explicitly asks for one.

## Output mode

Pick exactly one mode from the user's own words:

1. **Terminal ASCII (default).** `/showme` alone or with a topic, plus ordinary
   requests such as 「説明して」「図解して」. Answer in the chat reply. Write no
   file, open no browser, emit no HTML.
2. **HTML artifact.** Only on an explicit request for an HTML report/page, a
   rich visualization, or a browser view: 「HTMLで」「HTMLレポート」
   「リッチに」「ブラウザで見せて」, or an equivalent explicit phrase. "Make it
   visual" alone is not enough.

Never split a pane or write an HTML file in terminal mode.

## Terminal ASCII mode

- Read the relevant code first. Every node, edge, and label comes from the
  source or the conversation; never invent names.
- Emit terminal text only: no HTML, SVG, mermaid, images, or ANSI color. Draw
  boxes and connectors with Unicode box-drawing characters (┌ ─ ┐ │ └ ┘ ┬ ┴
  ├ ┤ ┼) so lines join seamlessly.
- Align by display width: box-drawing and ASCII are 1 cell, CJK is 2 cells;
  pad content accordingly and keep junction marks (┬ ┴ ┼) on pure
  box-drawing lines.
- Target 80 columns. If `COLUMNS` is set, use `min(COLUMNS - 4, 100)`.
- Start with a one-line title, put the diagram in a fenced `text` block, and add
  at most three bullets for behaviour the diagram cannot show. Never repeat the
  diagram in prose.
- Choose the form that makes the point clearest:
  1. Call tree for runtime nesting and call order.
  2. Data flow for values, transforms, and their boundaries.
  3. State machine for states, transitions, and guards.
  4. Indented outline for ownership, layers, or files.
  5. Sequence for time-ordered interaction between two or three actors.
  6. Diff-style when what changes is the point.
- Keep one idea per diagram. Stay within 24 lines and 15 nodes; collapse leaves
  as `... (N more)` and continue in a second diagram.

## HTML artifact mode

Only when explicitly requested.

### Flavour

The page must match the workspace theme. Read `DOTFILES_CATPPUCCIN_FLAVOUR` and
accept `latte`, `frappe`, `macchiato`, or `mocha`; when it is unset or invalid,
use `mocha`. Latte workspaces (`omp++ --light`, `omo --light`, and any pane
started with a Latte terminal) export `latte`. Never hardcode Mocha.

- `latte`: light page. Use `base #eff1f5` for the page background, `mantle
  #e6e9ef`/`crust #dce0e8` for recessed surfaces, and dark text (`text #4c4f69`,
  `subtext0 #6c6f85`). Do not declare `color-scheme: dark`.
- `frappe`, `macchiato`, `mocha`: dark page using that flavour's base, mantle,
  crust, and text.

Apply the palette to the background, text, borders, code blocks, and diagrams.
Keep contrast at least 4.5:1. Do not use `prefers-color-scheme` media queries:
the flavour is fixed by the workspace, not by the viewer's OS.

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

### Steps

1. Create one polished, self-contained HTML artifact. Write it beside the
   repository only when it is an intentional project deliverable; otherwise use
   a temporary file under `${TMPDIR:-/tmp}`.
2. Use semantic HTML, inline CSS, and SVG where useful. Do not add dependencies,
   load remote scripts, or use external assets unless the user explicitly asks.
3. Use real labels and data from the conversation. Give the page clear visual
   hierarchy, high contrast, responsive layout, and useful detail rather than a
   prose document placed in cards. Avoid animation unless motion is the topic.
4. Open it beside the conversation with `terminal-browser`, even when an inline
   diagram would have been sufficient. Outside Herdr, use:

   ```bash
   terminal-browser open "/absolute/path/to/showme-topic.html" --split right
   ```

   Inside Herdr (`HERDR_ENV=1`), the OpenCode TUI may overwrite the terminal title
   that `terminal-browser --split` uses to find its parent pane. Instead, inspect
   the current pane dimensions and split through Herdr. Use a right split only
   when both resulting panes can remain at least 70 columns wide. Otherwise use a
   down split when both panes can remain at least 24 rows tall:

   ```bash
   layout="$(herdr pane layout --current)"
   width="$(printf '%s\n' "$layout" | jq -r --arg pane "$HERDR_PANE_ID" '.result.layout.panes[] | select(.pane_id == $pane) | .rect.width')"
   height="$(printf '%s\n' "$layout" | jq -r --arg pane "$HERDR_PANE_ID" '.result.layout.panes[] | select(.pane_id == $pane) | .rect.height')"
   if [ "$width" -ge 140 ]; then
     direction=right
   elif [ "$height" -ge 48 ]; then
     direction=down
   elif [ "$((width * 48))" -ge "$((height * 140))" ]; then
     direction=right
   else
     direction=down
   fi
   result="$(herdr pane split "$HERDR_PANE_ID" --direction "$direction" --ratio 0.5)"
   browser_pane="$(printf '%s\n' "$result" | jq -r '.result.pane.pane_id')"
   herdr pane run "$browser_pane" 'terminal-browser open "/absolute/path/to/showme-topic.html"'
   ```

   Do not focus the new pane or send raw keys to it.
5. Outside Herdr, verify with `terminal-browser ls --all --json` and inspect the
   page using explicit `--browser`/`--tab` selectors with `terminal-browser
   action` when practical. Inside Herdr, verify the returned pane with `herdr
   pane get`; its terminal title should start with `terminal-browser:`. Do not
   call `terminal-browser ls` from the OpenCode pane because it has the same
   terminal-title discovery limitation as `--split`.
6. Report the artifact path in one short line. Do not leave generated files in
   the repository unless the user requested a durable artifact.

If `terminal-browser` is unavailable or opening fails, report that limitation
and provide the best inline visualization instead of installing dependencies.
