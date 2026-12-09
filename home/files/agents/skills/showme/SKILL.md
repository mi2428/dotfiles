---
name: showme
description: >-
  Explains the current topic for /showme or an explicit SVG, HTML, rich-report, or browser-view request.
  Uses SVG by default for non-trivial visual explanations, terminal ASCII for explicitly simple or plain requests, and an ephemeral HTML artifact only for explicit HTML or rich requests.
  Combines a text table with an SVG diagram when each adds a different view.
  Opens HTML beside the conversation and detects the Herdr app and the Herdr 0.9 TUI separately.
  Saves durable findings to ~/brain when that vault exists, never the SVG or HTML artifact.
  Never use for plain-text-only requests; use ascii-explain instead.
---

# Showme

Produce the clearest visual answer for the request.
Choose a primary medium and add complementary forms when they help.
Keep the chat reply short and put the durable findings in the Obsidian note.

## Document map

1. Read the first-read rules.
2. Choose the primary medium.
3. Follow the shared evidence rules.
4. Follow the primary and supporting medium contracts.
5. Verify the rendered surface.
6. Save the Obsidian note.
7. Complete the finish checklist.

## Read this first

- Read the request and choose the primary medium from the table below.
- Combine complementary forms when they add a different view.
- A text table may accompany an SVG diagram.
- Use SVG for non-trivial visual explanations even when the user did not name a medium.
- Use terminal ASCII only for explicitly simple or plain requests, a trivial table, or a short flow.
- Do not use HTML unless the request asks for HTML or a rich report.
- Do not switch to HTML because a topic merely feels visual.
- Do not ask which medium to use when an explicit trigger is present.
- Read the relevant code or data before drawing.
- Every node, edge, label, number, and unit must come from the source or the conversation.
- Never invent names, values, relationships, or units.
- If a required tool fails, still write the note and report the exact failure.
- Do not install dependencies to satisfy this skill.
- Do not write any SVG or HTML artifact into `$HOME/brain`.

## Choose the primary medium

Quick decision:
- An explicit HTML or rich-report signal selects HTML mode.
- An explicit terminal, ASCII, plain, simple, or text signal selects Terminal ASCII mode.
- An explicit SVG signal selects SVG mode.
- A non-trivial visualization with no explicit medium selects SVG mode by default.
- A trivial table or a short flow may stay in Terminal ASCII or a text table.

| User signal | Primary medium | Delivery |
|---|---|---|
| `/showme`, `説明して`, `図解して`, `可視化して`, another visualization request | Auto: SVG by default | One fenced `svg` block when the visual is non-trivial; Terminal ASCII when it is trivial. |
| `簡単に`, `シンプルに`, `ASCIIで`, `ターミナルで`, `plain`, `textで` | Terminal ASCII | One fenced `text` block; a short text table is allowed. |
| `SVGで`, `SVGポスター`, `1枚絵で`, `1枚で`, `構成図をSVGで`, `図を1枚で` | SVG | One fenced `svg` block and a file under `${TMPDIR:-/tmp}`. |
| `HTMLで`, `HTMLレポート`, `リッチに`, `リッチなレポート`, `レポートにして`, `ブラウザで見せて`, `HTML report`, `rich report`, `browser view` | HTML artifact | One page under `${TMPDIR:-/tmp}` opened in terminal-browser. |

`リッチに` alone selects HTML mode.
`SVG` or `1枚絵` alone selects SVG mode.
`図解して` alone is a visualization request and selects SVG by default.
`簡単に` or `シンプルに` selects Terminal ASCII mode.
A topic that looks like a diagram does not select HTML by itself.
If the user explicitly asks for a chart without naming a medium, use SVG mode when the chart needs custom layout or labels; otherwise use a Markdown table and let `tui.autoGraph` chart it.
Do not use SVG mode for a long-form report, a multi-section document, or an interactive page.
Do not use HTML mode for a one-screen diagram that SVG can handle.
A text table of exact values and an SVG chart of the pattern may coexist in one answer.
A second copy of the same chart, or the same explanatory sentence in two forms, is duplication.

## Shared evidence rules

- Read the relevant source files, data, or conversation before choosing a visual form.
- Prefer the smallest visual that answers the question.
- Keep one idea per visual.
- A text table of exact values and an SVG chart of the pattern are complementary.
- Do not repeat the same visual form or the same explanatory sentence twice.
- Show units and direction when a value can be read in more than one way.
- Mark estimates, inferences, and unverified values explicitly.
- Keep `file:line` references for the Obsidian note.
- Do not expose transcripts, tool logs, hidden reasoning, or the `/showme` invocation in the artifact.

## Cost and medium selection

- Terminal ASCII is the cheapest and most copyable medium; use it for explicit plain requests and trivial visuals.
- SVG is the default for non-trivial visual explanations.
- SVG is a middle-cost medium: more expressive than ASCII, cheaper to render than HTML, but coordinate layout and visual QA add work.
- HTML is the most expensive medium at runtime because it requires a browser or terminal-browser and a rendered-page check.
- A dense SVG poster can cost roughly 5–10k output tokens; QA iterations often cost more than the first draft.
- Do not hand-author SVG for a simple numeric comparison.
- Use a Markdown table and let `tui.autoGraph` chart it when the table is the point.
- Use SVG when color, custom shapes, precise layout, or more than 15 nodes carry meaning that text cannot.
- A text table can accompany the SVG when it provides exact values that the SVG summarizes.

## Terminal ASCII mode

Use this mode for explicit ASCII, terminal, plain, simple, or text requests.
Use this mode for a trivial table or a short flow that fits comfortably.
Do not use this mode as a constraint on complex content.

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
Stay within 24 lines and 15 nodes.
Collapse leaves as `... (N more)` and continue in a second diagram.
If the relationship cannot fit within 24 lines and 15 nodes, split it into two diagrams.
If it still cannot be read, switch to SVG instead of compressing it further.
Terminal ASCII is a fallback for simple content, not a constraint on complex content.

## SVG mode

SVG is the default for non-trivial visual explanations.
Choose SVG even when the user did not explicitly ask for SVG, as long as the visual is more than a trivial table or a short flow.

### Use SVG when

- The user explicitly asks for SVG, an SVG poster, or a one-page visual.
- The visual is intricate enough that terminal ASCII would be cramped or unreadable.
- The visual needs color, custom shapes, precise layout, or more than 15 nodes.
- The result is a static one-screen poster, chart, or architecture diagram.
- The result is not a long-form report or an interactive page.

### SVG output contract

- Pick a stable kebab-case slug from the topic.
- Write the SVG to `${TMPDIR:-/tmp}/showme-<slug>.svg`.
- Emit the same SVG in exactly one fenced `svg` block unless the user asks for multiple files.
- Start with `<svg xmlns="http://www.w3.org/2000/svg" viewBox="..." width="..." height="..." role="img">`.
- Include a `<title>` and a `<desc>` with the subject and the data source.
- Use `system-ui`, `-apple-system`, `Hiragino Sans`, `Noto Sans JP`, `sans-serif` for text.
- Use `currentColor` and theme variables only.
- Allowed theme variables are `--fg`, `--muted`, `--border`, `--surface`, `--accent`, `--success`, `--warning`, `--error`, and `--c1` through `--c6`.
- Never hardcode a Catppuccin hex value in an inline SVG.
- Never paint a full-canvas background.
- Use `--surface` only for cards, tracks, panels, and other bounded shapes.
- Do not use scripts, animation, `foreignObject`, external fonts, external images, or `href`.
- Keep one visual idea per file.
- A short text table may accompany the SVG when it provides exact values that the SVG summarizes.
- Do not repeat the same chart or the same explanatory sentence in another form.
- Include a legend, raw values, units, and a direction note when bars encode "better".
- Prefer rounded rectangles with `rx` and `stroke` for panels.
- Keep text large enough to remain readable after the renderer scales the canvas to the inline box.
- Verify the final text size in the QA render, not from the intrinsic font size.

### SVG layout and the inline box

- Do not record a fixed canvas width as a terminal measurement; terminal size is variable.
- Pick a design coordinate system for the SVG; its width and height are intrinsic, not terminal cells.
- Use any convenient coordinate system; only the aspect ratio and relative text sizes matter.
- The renderer scales the SVG into the inline image box.
- Inline SVG in the TUI is rasterized at the root `width` in CSS pixels. The renderer only downscales it to `tui.maxInlineImageColumns`; it never upscales it. `viewBox` alone does not set the rendered width.
- A root `width="960"` or `width="1200"` stays 960 or 1200 pixels even in a wider pane. Remove such fixed widths when the visual should fill the pane.
- Derive the target aspect ratio from the current inline box, not from a remembered pixel width.
- The inline image box is capped by `tui.maxInlineImageColumns` and `tui.maxInlineImageRows`.
- With the default `maxInlineImageColumns=100`, an image can occupy at most 100 terminal columns even in a wider pane.
- Set `tui.maxInlineImageColumns=0` to remove the column cap, and set `tui.maxInlineImageRows=0` when height should follow the viewport. Removing the cap does not enlarge an SVG whose root width is already small.
- A wide aspect (roughly 2.5–2.9:1 for a 100-column × 20-row box) reduces height binding.
- Do not copy a canvas size from a previous answer; recompute the aspect for the current request.
- Avoid very tall canvases for a 3×3 grid when the height cap is 20 rows.
- Respect the configured caps; their defaults are `tui.maxInlineImageColumns=100`, `tui.maxInlineImageRows=20`, and `tui.maxInlineImages=8`. Full-width SVG overrides the column and row caps for the session as described below.
- An inline image is placed at the pane width available when it is emitted.
- Terminal history does not reflow an inline image when the pane is resized later.
- If the user asks for full width, set `tui.maxInlineImageColumns=0` and also make the root `width` at least the pane's pixel width before emitting.
- Re-emit the SVG after layout edits instead of assuming the history will resize.
- If a dense diagram cannot be read at the inline limits, say so and suggest raising `tui.maxInlineImageRows` or opening the SVG in a browser.
- Still deliver the SVG when the inline view is constrained.

### Inline legibility in markdown-column renderers

- Some clients place the SVG in the message text column and rasterize it smaller than the pane, while showing tool images at full pane width. A client measured in this workspace rendered a 1120 px canvas at ~925 px (0.83×). Measure the inline width from a screenshot before fixing type sizes; treat the ratio as local to that client.
- Size type for the final scale, not the canvas. At 0.83×, 16 px body text lands near 13 px and 14 px lands near 12 px. For a 1120-wide canvas, keep body text at least 16 px, card titles at least 22 px, and the page title at least 28 px; scale those proportions for other canvases.
- Do not rely on `var(--surface)` for large card fills. In some clients it resolves darker than the page background, and small `var(--muted)` text on it falls below readable contrast. Prefer `fill="none"` cards with `var(--border)` strokes, and use `currentColor` for descriptions and inline code.
- Reserve `var(--muted)` for large secondary labels, and verify small-text contrast at the rendered size, not from the source palette.
- QA at both intrinsic width and the measured inline width. Downscaling changes apparent stroke weight and contrast even when the geometry is unchanged.

### Full-width SVG contract

- "Full width" means the rendered raster fills the pane's available text width, not the SVG's `viewBox` or a fixed 960 px canvas.
- For a primary inline SVG in the TUI, make full width the default. Set the root `width` to at least the current pane's CSS pixel width, measured for this display, while keeping the `viewBox` and aspect ratio unchanged. The renderer downscales this to the pane; it cannot upscale a narrow SVG.
- Do not copy a fixed width from this skill or an earlier answer. Derive the width from the current pane. If the pane pixel width cannot be measured, do not claim full width: use the HTML artifact fallback for exact width.
- Set `tui.maxInlineImageColumns=0` for the session before emitting when the runtime allows it. Set `tui.maxInlineImageRows=0` too when height should follow the pane.
- Setting the cap to 0 is necessary but not sufficient: it only removes the upper bound. If the root `width` is smaller than the pane, the image remains that size.
- Write those settings through `cfg://tui/maxInlineImageColumns` and `cfg://tui/maxInlineImageRows`; they are session-only unless the user asks to persist them.
- If the config write is denied or unavailable (for example in a subagent), use the measured root width anyway. If the active cap is still the default 100 columns and cannot be changed, use the HTML artifact fallback or report the cap.
- The default 100-column cap and a 960-wide SVG are two separate limits. Clearing only one leaves the image narrow.
- If the setting cannot be changed, do not silently accept the cap: use an HTML artifact with `svg { display:block; width:100vw; height:auto; }`, or state the measured cap.
- Always put explicit `width` and `height` attributes on the root `<svg>`, and use `width:100%; height:auto` when embedding in HTML. `viewBox` alone is not proof of full width.
- After rendering, measure the raster width against the pane's text width. If the SVG is below roughly 90% of the available width, first increase the root `width` (keeping the aspect ratio); only then recheck the cap. Fix it before claiming success.
- Record the measured ratio in the QA note, not in the chat reply.

### SVG design patterns

- Use a 3×3 grid for nine metrics, a two-column list for nine to twelve metrics, and a single wide scorecard for a long metric list.
- Use paired horizontal bars for two-series comparisons.
- Normalize each panel independently and state that longer bars mean better.
- Put the winner or the verdict in a separate footer band.
- Keep the same series order in every panel and in the legend.
- Use `--c1` for the first series and `--c2` for the second series unless the theme makes them indistinguishable.
- If `--c1` and `--c2` are too close, use `--c1` and `--muted` for the second series.
- Use step-number circles for ordered architecture flows.
- Use dashed group panels for host, guest, VM, and external boundaries.
- Use dashed arrows for tunnels, trunks, control planes, and cross-boundary links.
- Use solid arrows for direct data flow.

### SVG QA gate

- Write the SVG file before rendering it.
- Render it at intrinsic size in a browser or WebKit.
- Measure every text bounding box against the viewBox.
- Check for text overflow, clipping, and accidental overlap.
- Check panel edges, 1 px margins, bar widths, legend entries, CJK widths, and contrast.
- Check contrast again at the measured inline scale; a card fill and `--muted` combination that passes at intrinsic size can fail there.
- Fix every measured mismatch.
- Re-render after the last edit.
- Do not claim the SVG is done without this visual evidence.
- If no browser or WebKit is available, validate the XML and state the visual limitation explicitly.
- Keep the QA artifact out of the reply and out of `$HOME/brain`.

### SVG cost guardrails

- Do not hand-author SVG for a simple bar chart.
- Do not hand-author SVG when a Markdown table plus `tui.autoGraph` answers the question.
- Do not add decorative gradients, glows, or shadows that do not carry information.
- Do not iterate on colors before the layout and text fit are correct.
- Prefer one clean render over many speculative style changes.

## HTML artifact mode

The page is the report.
Do not paste its body into chat and do not end with terminal prose instead of the artifact.
Use HTML mode when the user asks for a long report, multiple sections, responsive layout, or an interactive page.
Do not use HTML mode for a one-screen diagram that SVG can handle.
An HTML page may contain SVG and text tables.

Pick a stable kebab-case slug from the topic.
Always write the page to `${TMPDIR:-/tmp}/showme-<slug>.html`.
Never write the HTML artifact into `$HOME/brain`: the page is ephemeral, and the Obsidian note is the durable record.

Use semantic HTML, inline CSS, and SVG where useful.
Do not add dependencies, load remote scripts, or use external assets unless the user explicitly asks.
Use real labels and data from the conversation.
Give the page clear visual hierarchy, high contrast, responsive layout, and useful detail rather than a prose document placed in cards.
Avoid animation unless motion is the topic.
Read the HTML theme palette below before writing the HTML.

### HTML theme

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

Herdr names two unrelated programs.
Check the environment before splitting; their CLIs are not interchangeable.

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

Use this branch when `HC_TERMINAL_ID` is set.
A process tree under `herdr-core` also identifies the Herdr app when the variable is missing.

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
- Add a factual summary of one to three sentences.
- In Terminal ASCII mode, include the final diagram and its bullets.
- In SVG mode, include the key findings, the visual's purpose, and the data sources; do not paste the full SVG.
- In a mixed answer, record the primary medium and the role of each supporting form.
- In HTML mode, include the key findings and sources; do not copy the page, embed it, or link to the temporary artifact.
- Add a `## Sources` section with `file:line` references or the conversation facts used.
- Do not include transcripts, tool logs, hidden reasoning, or the `/showme` invocation.

## Finish

Check every applicable box before replying:
- [ ] A primary medium is chosen.
- [ ] The primary medium matches the request and complexity.
- [ ] Terminal ASCII is used only for explicit plain requests, trivial tables, or short flows.
- [ ] Non-trivial visual explanations use SVG even without an explicit SVG request.
- [ ] Supporting forms add a different view and do not duplicate the same content.
- [ ] Terminal ASCII output contains no images, SVG, or color when Terminal ASCII is the primary medium.
- [ ] SVG output is one fenced `svg` block and the file exists under `${TMPDIR:-/tmp}`.
- [ ] SVG output uses theme variables and no hardcoded palette.
- [ ] SVG output was rendered at intrinsic size and checked for overflow or clipping.
- [ ] Inline SVG root width is at least the measured pane width; the rendered raster fills at least 90% of the pane.
- [ ] HTML request produced an opened artifact.
- [ ] A Herdr app HTML request split the calling pane and started terminal-browser inside it.
- [ ] A Herdr 0.9 TUI HTML request used `herdr pane split`.
- [ ] No SVG or HTML artifact was written under `$HOME/brain`.
- [ ] The Obsidian note exists when `$HOME/brain` exists.
- [ ] The reply names the note path and, in SVG or HTML mode, the artifact path.

Keep prose outside the artifact to at most four lines.
Do not send the final message while an applicable box is unchecked.
