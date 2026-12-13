---
name: showme
description: >-
  Writes a durable, visually dense report page for /showme into the private showme site (~/io/showme),
  and answers quick questions in chat with an SVG or a table.
  Use for /showme, "調べたことを残して", code tours, design reviews, spike write-ups, or any request
  to document what was read. The page is published at localhost:8130 with metadata, tags, and figures.
  Never leaves an HTML file in /tmp; the report is the deliverable.
---

# showme

The artifact is a page in `~/io/showme`, not a file in `/tmp` and not a chat message.
The page is read months later by someone who forgot what was investigated.

## Choose the output

| Request | Output |
|---|---|
| `/showme`, 調査して残して, コードツアー, 設計レビュー, spike, "あのとき調べた" | **Report page** in `~/io/showme` |
| quick question that needs one picture (図解して, 可視化して) and no durable artifact | chat: one `svg` block, or a Markdown table |
| explicitly "簡単に/ASCII/plain" | chat: one `text` block, box drawing |

When in doubt, write the page. A one-screen answer that was worth researching is worth a page.

## Report workflow

1. Read the code, not the old report. The page must be re-derivable from the repository.
   For a re-run of an earlier report, start from its HTML under
   `/run/media/teo/BACKUP/sakura/docs/*.html` **only** to recover *what was asked*, then re-read
   the source at the current commit.
2. **Inventory the original's figures before writing.** Count `<svg>` blocks and `rect` per
   figure in the original. The new page must carry at least the same number of drawings at the
   same or greater node count. Losing a rich original figure is the most common regression:
   a page that reads fine but shows less than the source it replaces is not done.
3. Create the page: `make new ARGS='--kind code-tour --slug foo --title "Foo" --project bar'`.
   `make new` scaffolds the metadata table, the nav entry, and picks the commit from the checkout.
4. Write the body. **The shape is yours** — `## 要約` first (convention), then whatever order
   makes this subject clearest: prose, numbered steps, tables, cases. `make check` validates only
   the frontmatter, the metadata table, and that cited paths exist at the cited commit; it never
   rules on sections, citation count, or length.
   - Metadata table (required): kind, `repo@shorthash`, date, model, status. One row, one line.
   - Citations: the sentence carries the basename and lines, the footnote carries the path
     and the very same lines. Prose is `` (`desiredstate.go:46-58`) `` — **always the
     basename**, never a directory, even when the repository has several files with that
     name: the footnote the marker points at is the disambiguator. The *first* mention of a
     file gets a footnote marker, and the footnote repeats the lines and links the pinned
     file:

     ```
     [^7]: [`nfed/frr/desiredstate.go:46-58`](<permalink>/nfed/frr/desiredstate.go#L46-L58)
     ```

     A page with two `desiredstate.go` files simply has two footnotes with different paths;
     `check` matches each citation to its own footnote and fails a footnote without lines,
     with lines that disagree with the prose, or with a path absent from the pinned commit.
     Root-relative prose paths and a hand-written `## Sources` section belong nowhere: the
     footnote block is the source list. A figure caption cites the same basename (it cannot
     hold a marker); no line-number-free file mention needs one.
5. Draw the figures. See the figure grammar below.
6. `make build` (runs `navtags`, `check`, `figcheck`, `--strict`). Fix every error.
7. Look at the result in a browser: `http://localhost:8130/<kind>s/<slug>/`, light and dark,
   desktop 1365px and mobile 390px. Measure, do not guess.
   Switch theme by setting `document.body.dataset.mdColorScheme` to `slate` or `default`;
   never delete the attribute — the palette variables live on it and an unset value paints
   figure fills black.
8. Leave `status: draft`. The reader who re-reads the page sets `accepted`.

## Figure grammar

The figure is the reason the page exists. **Draw as many as the explanation needs** — one per idea,
three to six per tour is normal. A figure that only restates a sentence is the one thing to drop;
information the original report drew must never disappear.

Inline `<svg>` inside `<figure class="fig">`. A drawing never leaves the article column: a page
never overrides layout for a figure, because that breaks the next restyle. A wide poster is a
thumbnail in the column and opens at 1:1 when clicked (the site's dialog does that for every
figure), so detail survives without reflowing the prose.
Use `viewBox="0 0 760 H"` for a column figure and `viewBox="0 0 1200 H"` for a poster
(`class="fig fig--wide"`). Both render at the column width; the click-through is where the
poster is read, and a phone pans it there instead of shrinking the type.
`templates/figures/{flow,layers,sequence,compare}.md` show the four starting shapes; hand-draw
anything else the idea needs.

**Pick the form the idea asks for.** Do not force every idea into boxes and arrows:

| Idea | Form |
|---|---|
| ordered work, one request's journey | numbered circles down a column, values in the margin |
| which device a frame crosses, where it is encapsulated | topology: devices, links, dashed panels for host / NFE / external |
| two or three alternatives side by side | one panel per case, each keeping the whole chain and its own values |
| which path is *not* taken | the taken path solid, the skipped one dashed (`node--ghost`), labelled 「通らない経路」 |
| nine numbers to compare | 3×3 grid, normalized per panel, same series order everywhere |
| two series over several items | paired horizontal bars, legend, verdict in a footer band |
| who talks to whom, in time | lifelines for two or three actors |
| states and guards | states, transitions, guard labels |

Dashed arrows mean tunnel, trunk, or control plane; solid arrows mean direct data flow. Series
color is `--fig-c1`…`--fig-c6` (blue, mauve, green, peach, teal, pink) and keeps the same order in
every panel and in the legend. Color carries meaning; identical grey boxes carry none.

Type: set `font-size` per role on the element (`15` body, `13` mono, `22` title, `12` note).
A 760 canvas lands near 1:1 in the article column; a 1200 poster lands at about 0.57 and is
meant to be opened. A 760 figure on a phone keeps 640px and scrolls; never shrink type below 13
to fit a phone.

Colors are inline theme variables, exactly as in the hand-drawn originals: `fill="var(--fig-surface)"`,
`stroke="var(--fig-border)"`, `fill="var(--fig-c3)"`, `fill="var(--fig-muted)"`. Never a raw hex,
never `style`, never an external asset; light and dark follow the palette.

When you do draw a vertical chain by hand, these numbers render without clipping: box `height=46`,
row `step=64`, edge to `bottom+9`, arrowhead apex `bottom+16`, canvas
`top + (n-1)*64 + 46 + 44`, footer baseline `height-16`. A box label needs 6px of side padding.
They are a shortcut, not a rule: if the idea needs a 1200×900 poster with 40 labels, draw that.

`<title>` and `<desc>` are mandatory and say what the figure shows and where the data is from.
`figcheck` hard-fails only on broken things (XML, missing viewBox/title, raw hex, a figure not
wrapped in `figure.fig`); text near a box edge is a warning to eyeball, not a licence to cut.
Every value comes from the code or the run (`VTEP .129`, `:50052`, `br268053`); never invent one.
Figures and tables divide the work: the figure shows the shape, the table the exact values.

## Chat answers

- Keep prose outside a figure to at most four lines.
- Do not paste a figure's content again as prose.
- After a report is published, the chat reply is: what changed, the URL, the checks that ran.
  Not a summary of the page.

## Vocabulary that survives time

- Titles are nouns: `BGP Route Server`, `NFE インスタンス`. Not "〜を解き明かす".
  A title must be findable months later without remembering the framing.
- Tags from `tags.txt` only, in two layers: `project:<p>` and `topic:<t>`, max 3 topics.
- The nav is generated: `コードツアー > <repo> > <page>`. Never edit `zensical.toml` by hand.

## Never

- Write an artifact into `/tmp` or `$HOME/brain`. `/tmp` is for scratch during QA only.
- Copy an old report's prose into a new page. Re-read the source and write again.
- Publish with `make build` failing on a real error (malformed SVG, missing `<title>`, raw hex,
  metadata table disagreeing with frontmatter, cited path that does not exist).
- Ship a figure that only restates a sentence in shapes. The fix is to draw the information that
  only a picture can carry, not to delete the figure for the grid's sake.
- Cut sections, figures, or citations to make a check pass. If a check blocks a clearer
  explanation, the check is wrong — change it in the repo.
