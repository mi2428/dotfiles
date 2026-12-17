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

## Inline SVG figures

OMP rasterizes fenced `svg` blocks and `read <path>.svg:img` with a standalone renderer that never receives the terminal theme. The showme skill's theme-variable contract breaks here: `fill="var(--fg)"`, `var(--muted)`, `var(--surface)`, `var(--accent)`, and `var(--c1)` through `var(--c6)` stay unresolved and render black. On a Catppuccin Mocha terminal that is black on a dark background, so the figure looks empty. Bare `currentColor` is also black unless the SVG itself sets `color`.

Use explicit hex colors for OMP figures, even though showme forbids them for web clients:

- Read `DOTFILES_CATPPUCCIN_FLAVOUR` (`latte`, `frappe`, `macchiato`, or `mocha`; default `mocha`) and take values from the showme palette table. Never assume Mocha blindly.
- Paint the canvas or a bounded card with `base` or `mantle`, and use `text` for primary labels, `subtext0` for secondary text, and `surface1`/`overlay0` for borders. OMP composites transparent pixels onto the terminal background, so transparent artwork can pass `:img` QA on white and still vanish in the TUI.
- Use accent colors only for meaning: `--c1`-style series become explicit `blue`, `green`, `mauve`, and so on. Do not use gradients, glows, or shadows.
- Keep primary body text at least 22 px, secondary lines at least 20 px, and titles at least 32 px on a 1200 px canvas; scale those proportions for other widths. CJK and Latin mixed labels need the same minimum.
- Size the root `width` to the pane's pixel width when it is known; OMP never upscales a narrower SVG. When it is unknown, 1200 px is a safe default.
- Follow every other showme SVG rule: `viewBox`, `role="img"`, `<title>`/`<desc>`, explicit root width and height, one visual idea, no scripts, animation, `foreignObject`, external fonts, images, or `href`.
- QA with the same path the TUI uses: write the file, then `read <file>.svg:img`, and inspect the rendered raster for black-on-black text, clipped labels, missing arrowheads, and unreadable sizes. Re-render after the last edit.
- Minimal palettes. Mocha: base `#1e1e2e`, mantle `#181825`, text `#cdd6f4`, subtext0 `#a6adc8`, surface1 `#45475a`, overlay0 `#6c7086`, blue `#89b4fa`, green `#a6e3a1`, yellow `#f9e2af`, red `#f38ba8`, mauve `#cba6f7`, teal `#94e2d5`. Latte: base `#eff1f5`, mantle `#e6e9ef`, text `#4c4f69`, subtext0 `#6c6f85`, surface1 `#bcc0cc`, overlay0 `#9ca0b0`, blue `#1e66f5`, green `#40a02b`, yellow `#df8e1d`, red `#d20f39`, mauve `#8839ef`, teal `#179299`.

