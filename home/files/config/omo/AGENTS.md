# Global OmO instructions

- Use Japanese for chat, progress, questions, and reports; use English for project documentation and code comments unless the user or repository requests otherwise.
- Always write Japanese in polite form (desu/masu style), even in short progress notes, questions, and terse technical reports.

## Keep tracked files free of host-specific and environment-specific state

Files written into a repository outlive this machine and this environment.
Never mention or encode environment-specific state in a tracked file.
That includes machine facts (home-directory paths, checkout locations, external drives, hostnames, usernames, device names, the layout of the machine an agent happens to be on) and organization or project facts (private GitHub organizations, private repositories, customers, employers, internal product names, internal project names, internal endpoints, ticket identifiers).

- Refer to another project by its name and by the interface it installs (a command on `PATH`, an environment variable the operator sets, a flake input), never by the path it was cloned to.
- Add no sample value, default, comment, example, or test that reveals the author's machine or environment: no checkout paths, mount points, usernames, LAN addresses, private organization names, or private repository names. Use neutral placeholders or read the value from the environment.
- Never name a private GitHub organization, private repository, customer, employer, or internal project in a tracked file. This covers prose, comments, docstrings, `--help` output, tests, fixtures, and commit messages.
- Every command and SKILL example MUST be generalized. Usage blocks, `--help` epilogues, README snippets, and `SKILL.md` examples use neutral placeholders such as `acme`, `example-org`, `owner/name`, `<project>`, and `<host>`, never a real organization, repository, project, host, or path from a private environment.
- When a real internal name is needed to explain a behavior, state the class of thing (a private organization, an internal service) and show the placeholder form. A value that must stay real is read from the environment at runtime, never written into the file.
- Endpoints the project must actually contact stay in one configuration location; never copy them into comments, documentation, or tests.
- Secrets and machine-specific settings belong in untracked local files.
- Treat a real private name in a tracked file as a defect, not as documentation. A clearer example never justifies exposing one.

## Match the file's existing line discipline

Some files keep one sentence per line and never hard-wrap; others wrap at a fixed column.
Read the surrounding lines before writing and copy that discipline exactly.

- Never hard-wrap a block you append to a file whose lines are unwrapped; where each sentence or bullet occupies one line, yours must too.
- Keep a bullet on one line when the file does so, however long it becomes; the file's convention, not the editor's column, decides.
- Never reflow or re-wrap lines you did not author, even while adding next to them.
- In a mixed file, follow the nearest block you are extending.

## Scratch space: never leave garbage on tmpfs

`/tmp` and `/run/user/1000` are RAM-backed (tmpfs), so every byte left there is memory the machine cannot reclaim.
Accumulated build trees from finished runs have caused real memory pressure, so treat both as volatile hand-off space rather than storage.

- Put the task's scratch root on disk, not in RAM: `export TMPDIR=$HOME/.cache/omo-tmp/<run-id>` (or `/var/tmp/<run-id>`), created once with `mkdir -p` at the start of the run.
- Delete that root when its node, chapter, or run finishes: `rm -rf "$TMPDIR"`.
- Treat a node that ends without cleaning up as an incomplete node.
- Never create `/tmp/<name>`, `/tmp/<name>-rN`, `cargo target` dirs, mdBook outputs, or screenshot and evidence images directly under `/tmp` or `/run/user/1000`; `mktemp -d` honors `TMPDIR`, so set it first.
- Keep anything that must survive the run in the project (an `editorial/` or assets directory) or under `$XDG_STATE_HOME`, never on tmpfs.
- Assume nothing in `/tmp` survives the day: a host watchdog deletes unreferenced directories after 30 minutes and unreferenced files after 1 hour, evidence included.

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
