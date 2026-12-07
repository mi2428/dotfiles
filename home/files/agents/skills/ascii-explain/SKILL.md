---
name: ascii-explain
description: Explains code structure, logic, or data flow as plain-text ASCII diagrams directly in the terminal. Use when the user asks to explain, diagram, or visualize how code or a system works, including requests for ASCII, plain text, terminal-only output, 図解, 可視化, 構造解説, or ロジック説明. Never creates HTML, files, or browser panes.
---

# ASCII Explain

Explain the current topic with plain-text diagrams only. The reply must stay
complete after being copied into a log or a terminal without a renderer.

## Contract

- Read the relevant code before drawing. Every node, edge, and label comes
  from the source or the conversation; never invent names.
- Emit terminal text only: no HTML, SVG, mermaid, images, or ANSI color. Draw
  boxes with Unicode box-drawing characters (┌ ─ ┐ │ └ ┘ ┬ ┴). Never split a
  pane or open a browser.
- Write no files. The diagram lives in the chat reply.
- One idea per diagram. Split the explanation instead of shrinking the text.

## Choose the form

1. Call tree: runtime nesting and call order.
2. Data flow: values, transforms, and the boundaries between them.
3. State machine: states, transitions, and guards.
4. Indented outline: ownership, layers, or files when arrows add noise.
5. Sequence: time-ordered interaction between two or three actors.
6. Diff-style: what changes, when the change is the point.

## Layout rules

- Target 80 columns. If `COLUMNS` is set, use `min(COLUMNS - 4, 100)`.
  Verify the longest line before sending and reflow anything wider.
- Use Unicode box-drawing (┌ ─ ┐ │ └ ┘ ┬ ┴ ├ ┤ ┼) for boxes plus ASCII
  `^ v [ ] ( ) / \`, `->`, `<-`, `=>`, `-->`. Pad by display width: CJK is
  2 cells, box-drawing is 1.
- Indent two spaces per depth. Bias vertical: wide horizontal flows wrap
  poorly.
- Label each edge with the condition, argument, or event that triggers it.
- Put `file:line` or the symbol name on the node itself, not in a legend.
- Stay within 24 lines and 15 nodes per diagram. Collapse leaves as
  `... (N more)` and continue in a second diagram.

## Output

- Start with a one-line title. No preamble.
- Put the diagram in a fenced `text` block so spacing is preserved.
- Add at most three bullets, only for behaviour the diagram cannot show.
- Never repeat the diagram in prose.

Example:

```text
login(user)
  +-- validate(user)          auth/validate.ts:12
  |     +-- hash(input)       auth/hash.ts:4
  +-- issueToken(user)        auth/token.ts:31
        +-- saveSession(...)  db/session.ts:8  [fails closed]
```
