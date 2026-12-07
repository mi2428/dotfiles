# Global OmO instructions

- Use Japanese for chat, progress, questions, and reports; use English for project
  documentation and code comments unless the user or repository requests otherwise.
- Always write Japanese in polite form (です・ます調 with appropriate 敬語), even in
  short progress notes, questions, and terse technical reports.

## Agent memory (~/brain)

`~/brain` is the user's Obsidian vault and the shared long-term memory of all
agents (omp, OmO, OpenCode). The user has opted out of per-save review: agents
decide what to keep and save proactively. Accessing `~/brain` is authorized
regardless of working-directory rules.

- Hot memory `~/brain/MEMORY.md` (hard limit 2,200 chars, stated in front
  matter): read it when starting a substantive task. Proactively save user
  preferences, environment facts, corrections, project conventions, and
  completed-work summaries. When an add would exceed the limit, consolidate or
  remove stale entries in the same edit; never drop new entries silently.
- Durable findings: write investigation conclusions, decision rationales, and
  reusable procedures that exceed the hot-memory budget as one note per
  investigation in `~/brain/00 Inbox/`, with type/status/tags/created/updated
  front matter. Skip what is re-derivable from the repo or a short search, raw
  dumps, session ephemera, and anything containing credentials. Grep the vault
  for duplicates first.
- Recall: when stuck or before fresh research, `rg -il <topic> ~/brain` before
  rebuilding knowledge from scratch.
- When the user asks to organize memory (記憶の整理・棚卸し), triage `00 Inbox`
  into `20 Notes` / `10 Domains`, merge duplicates, move stale notes to
  `90 Archive`, compact `MEMORY.md` under its limit, and update
  `10 Domains/Knowledge MOC.md`.

## GUI changes require proactive pixel-level QA

Pixel-level QA is part of GUI implementation, never optional, and never something
the user must point out first. After every GUI change, before reporting completion:

- Capture the actual rendered surface, not just layout/JS values or a visual guess.
- Measure rendered pixels: left/top/right/bottom edges, widths, heights, 1px
  separators, gaps, padding, text baselines, alignment, colors, opacity,
  hover/active states, and collapsed/expanded states.
- Compare the measurement against the requested geometry and any reference image.
- Fix every measured mismatch, including off-by-1px/2px errors, and re-measure
  after the last edit.
- Do not claim the GUI change is done without this evidence. If the rendered
  surface genuinely cannot be captured, state the verification limit explicitly.
