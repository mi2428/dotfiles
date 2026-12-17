---
name: showme
description: >-
  Explains a topic with the clearest static visual and writes durable HTML reports that stand on
  their own months later. Use for /showme, 図解して, 可視化して, a table of values, 簡単に or ASCII,
  and for 調査して残して, コードツアー, 設計レビュー, spike, あのとき調べた when the findings should be
  kept. SVG for non-trivial explanations, terminal ASCII for explicitly simple requests, a text
  table when values are the point. When the showme-docs skill is installed, its site supplies the
  mechanics and publishing.
---

# showme

The medium follows the request. A report follows the reader who forgot.

## Choose the output

| Request | Output |
|---|---|
| `/showme`, 図解して, 可視化して, explain a structure | one inline `svg` block, chart-like and labelled |
| 簡単に, シンプルに, ASCIIで, ターミナルで, plain, textで, a trivial table or short flow | one `text` block with box drawing |
| values to compare, no shape to show | a Markdown table |
| HTML, rich report, レポートにして, ブラウザで見せて | HTML report |
| 調査して残して, コードツアー, 設計レビュー, spike, あのとき調べた | HTML report |

When in doubt, write the report. A one-screen answer that was worth researching is worth a page.

When the `showme-docs` skill is installed, the report is a page on that skill's published site and
its mechanics win: `make new`, `make build`, `figcheck`, `make publish`, `tags.txt`, the nav, and
the repository paths all come from `showme-docs`. The quality rules below still apply, because they
are what makes a report readable rather than merely published.

Without `showme-docs`, write a self-contained HTML page under `${TMPDIR:-/tmp}`, opened beside the
conversation, and never keep a durable report there.

## Report conventions

These hold for a throwaway page and for a published one alike.

1. **Read the source, not the old report.** The page must be re-derivable from the repository at a
   pinned commit. To revisit an earlier report, read it only to recover *what was asked*, then read
   the source again. Never copy its prose.
2. **Inventory the original's figures before writing.** Count the drawings and their nodes. A new
   page must carry at least the same information; losing a rich figure is the most common
   regression. A page that reads fine but shows less than the source it replaces is not done.
3. **Open with the answer.** A short summary first, then whatever order makes this subject
   clearest: prose, numbered steps, tables, cases. Do not pad a section to look thorough.
4. **State the provenance once, at the top.** One row: kind, `repo@<short hash>`, date, and the
   model that wrote it. A reader must be able to tell whether the page is still true.
5. **Titles are nouns.** `BGP Route Server`, `バッチスケジューラ`, not "〜を解き明かす". A title is
   found again months later without remembering the framing.

### Citations

The sentence carries the **basename and lines**; the footnote carries the **full path and the very
same lines**.

- Prose: `handler.go:46-58` — always the basename, never a directory, even when the repository
  has several files with that name. The footnote the marker points at is the disambiguator.
- The **first** mention of a file gets a marker; the footnote repeats the lines and links the
  pinned file: `[^7]: [widget/internal/handler.go:46-58](<permalink>#L46-L58)`.
- Two files sharing a basename simply get two footnotes with different paths.
- The footnote block **is** the source list. No separate `## Sources` section, no root-relative
  path in prose.
- A figure caption cites the same basename; it cannot hold a marker. A file mention with no line
  numbers needs no marker.
- Never invent a line range. If the citation is wrong, the report is wrong.

## Figures

The figure is usually the reason the page exists. **Draw as many as the explanation needs** — one
per idea, three to six per tour is normal. A figure that only restates a sentence is the one thing
to drop; information the original drew must never disappear.

**Pick the form the idea asks for.** Do not force every idea into boxes and arrows:

| Idea | Form |
|---|---|
| ordered work, one request's journey | numbered circles down a column, values in the margin |
| which device a frame crosses, where it is encapsulated | topology: devices, links, dashed panels for host / appliance / external |
| two or three alternatives side by side | one panel per case, each keeping the whole chain and its own values |
| which path is *not* taken | the taken path solid, the skipped one dashed, labelled 「通らない経路」 |
| nine numbers to compare | 3×3 grid, normalized per panel, same series order everywhere |
| two series over several items | paired horizontal bars, legend, verdict in a footer band |
| who talks to whom, in time | lifelines for two or three actors |
| states and guards | states, transitions, guard labels |

- Dashed arrows mean tunnel, trunk, or control plane; solid arrows mean direct data flow.
- Color carries meaning. Keep one series order across every panel and the legend, and do not paint
  identical grey boxes.
- Type is set per role, not inherited by accident: roughly 15px body, 13px mono, 22px title, 12px
  note at a 760-wide canvas. Never shrink below 13px to fit a phone.
- Size type for the rendered inline scale, not the canvas: the figure is rasterized at its root
  width and downscaled into the column, so measure the result (0.88× turns 12px into 10.5px) and
  re-check contrast there. Strokes thin out as the raster shrinks.
- Colors are theme variables, never raw hex: `fill="var(--fig-surface)"`,
  `stroke="var(--fig-border)"`, `fill="var(--fig-c3)"`. Light and dark must both work.
- `<title>` and `<desc>` are mandatory and say what the figure shows and where the data came from.
- Every value comes from the code or the run (`.129`, `:50052`, `br268053`); never invent one.
- Figures and tables divide the work: the figure shows the shape, the table the exact values.

A drawing never widens the article column. A poster is a thumbnail in the column and opens at 1:1
on click, so detail survives without reflowing the prose.

## Auto-graph tables

Clients that chart numeric tables themselves (OMP `tui.autoGraph`) draw the figure under a
Markdown table; the figure rules above never reach it. Check the chart that will appear before
you publish the table:

- A spread of 100× or more (1 next to 351) may go log: the small values pile onto the axis and the
  bars stop reading as magnitudes. Check the axis; draw that comparison yourself, or write it as
  prose or a list, when it lies.
- The canvas is narrow and fixed, and long row labels shrink the plot. Keep labels short, and let
  the table stay the record of the numbers, never the chart alone.
- If the chart would mislead, drop the Markdown table: a prose list is not charted.

## Verification

Look at the rendered result; do not trust the source. Check light and dark, desktop (about 1365px)
and mobile (about 390px), and measure what you claimed: column width, overflow, contrast, text that
collides with a box edge. Fix what the measurement shows, then look again after the last edit.

## Chat answers

- Keep prose outside the visual to at most four lines.
- Do not restate the diagram as prose.
- After a report is published, the reply is what changed, the URL, and the checks that ran — not a
  summary of the page.
- Never end an SVG, HTML, or rich request with only a terminal explanation.

## Throwaway HTML

Self-contained: semantic HTML, inline CSS, no remote assets or dependencies. Use the workspace
theme from `DOTFILES_CATPPUCCIN_FLAVOUR` (`latte` means a light page); never hardcode the dark
palette. Open the page in a new pane beside the conversation:

- Herdr app (`HC_TERMINAL_ID`): split with `herdr-app do pane.split`, then start
  `terminal-browser open <file>` inside it. `terminal-browser --split` has no adapter there.
- Herdr 0.9 TUI (`HERDR_ENV` or `HERDR_PANE_ID`): `herdr pane split --current --direction right`,
  then run `terminal-browser open <file>` in the new pane.
- Otherwise `terminal-browser open <file> --split right`; if unavailable, open the system browser
  and say it is not in a pane.

## Obsidian note

For a quick answer, when `$HOME/brain` exists, save or update `$HOME/brain/00 Inbox/showme-<slug>.md`
with a factual summary and a `## Sources` section. Never write the SVG or HTML artifact into
`$HOME/brain`. A durable report is its own record; do not duplicate it.

## Never

- Write a durable report into `/tmp`; `/tmp` is scratch during QA only.
- Copy an old report's prose instead of re-reading the source.
- Invent a value, a line range, or a relationship to make a diagram look complete.
- Ship a figure that only restates a sentence in shapes. Draw what only a picture can carry.
- Cut sections, figures, or citations to make a check pass. If a check blocks a clearer
  explanation, the check is wrong — change it.
