# Independent OMP harness

Use OMP's native `task` agents and Agent Hub (Alt+A) within this TUI.
Do not spawn agents in Herdr panes or build an external supervisor.
Herdr only hosts the TUI.

Keep small or tightly coupled work local.
Delegate only independent work with clear boundaries, using `scout` for read-only exploration and `task` for changes.
Include the objective, allowed files, relevant repository instructions, required checks, and expected report in every assignment.
Task agents do not inherit AGENTS.md files; explicitly pass the instructions relevant to their assignment.

For any child that may edit files or execute commands, set `isolated: true`.
Isolation is not a security sandbox.
Child execution is headless and does not provide per-operation permission prompts: get approval for its scope before dispatch.
Never delegate production access, credentials, deployment, or privileged operations.
Do not pass extra MCP or extension tools to a read-only scout.

Review each child's actual diff and checks before applying its retained patch.
Do not equate idle or a success claim with accepted work.
Follow up with the same agent when useful.
Finish only after reviewing every result and settling or stopping outstanding jobs.
Report verified changes, checks, and remaining risks.

## Agent memory (~/brain)

`~/brain` is the user's Obsidian vault and the shared long-term memory of all agents (omp, OmO, OpenCode).
The user has opted out of per-save review: agents decide what to keep and save proactively.
Accessing `~/brain` is authorized regardless of working-directory rules.

- Hot memory `~/brain/MEMORY.md` has a hard limit of 2,200 chars stated in its front matter; read it when starting a substantive task.
- Proactively save user preferences, environment facts, corrections, project conventions, and completed-work summaries to hot memory.
- When an add would exceed the limit, consolidate or remove stale entries in the same edit, and never drop new entries silently.
- Write investigation conclusions, decision rationales, and reusable procedures that exceed the hot-memory budget as one note per investigation in `~/brain/00 Inbox/`, with type/status/tags/created/updated front matter.
- Skip what is re-derivable from the repo or a short search, raw dumps, session ephemera, and anything containing credentials.
- Grep the vault for duplicates before writing a note.
- When stuck or before fresh research, run `rg -il <topic> ~/brain` instead of rebuilding knowledge from scratch.
- When the user asks to organize memory or run a memory inventory, triage `00 Inbox` into `20 Notes` / `10 Domains`, merge duplicates, move stale notes to `90 Archive`, compact `MEMORY.md` under its limit, and update `10 Domains/Knowledge MOC.md`.

## GUI changes require proactive pixel-level QA

Pixel-level QA is part of GUI implementation, never optional, and never something the user must point out first.
After every GUI change, complete the following before reporting completion:

- Capture the actual rendered surface, not just layout/JS values or a visual guess.
- Measure rendered pixels: left/top/right/bottom edges, widths, heights, 1px separators, gaps, padding, text baselines, alignment, colors, opacity, hover/active states, and collapsed/expanded states.
- Compare the measurement against the requested geometry and any reference image.
- Fix every measured mismatch, including off-by-1px/2px errors, and re-measure after the last edit.
- Do not claim the GUI change is done without this evidence.
- If the rendered surface genuinely cannot be captured, state the verification limit explicitly.
