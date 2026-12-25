## OMP harness

- Use OMP's native `task` agents and Agent Hub (Alt+A) within this TUI.
- Do not spawn agents in Herdr panes or build an external supervisor. Herdr only hosts the TUI.
- Keep small or tightly coupled work local.
- Delegate only independent work with clear boundaries, using `scout` for read-only exploration and `task` for changes.
- Include the objective, allowed files, relevant repository instructions, required checks, and expected report in every assignment.
- Task agents do not inherit AGENTS.md files; explicitly pass the instructions relevant to their assignment.
- For any child that may edit files or execute commands, set `isolated: true`. Isolation is not a security sandbox.
- Child execution is headless and does not provide per-operation permission prompts: get approval for its scope before dispatch.
- Never delegate production access, credentials, deployment, or privileged operations.
- Do not pass extra MCP or extension tools to a read-only scout.
- Review each child's actual diff and checks before applying its retained patch.
- Do not equate idle or a success claim with accepted work.
- Follow up with the same agent when useful.
- Finish only after reviewing every result and settling or stopping outstanding jobs.
- Report verified changes, checks, and remaining risks.

## Computer Use (desktop automation)

- Drive the desktop through element handles: `el.press`, `el.type`, `el.click`, `el.selectText`, `el.perform`.
- Element input reaches its app in the background and never moves the user's keyboard focus, so it is the default for every GUI request.
- Do not aim window-level input at a window that is not its app's key window: `win.press`, `win.click`, `win.raise`, and `takeover: true` are refused there.
- Read `UserIntervened: … not its key window`, `UserIntervened: the user was using <app>`, and `InputFailed: … could not be confirmed as the exact frontmost key window` as "act on elements instead", never as "retry with a longer wait".
- `el.setValue` is refused on Chromium text fields (`AxFailed … use el.type(text)`); replace content with `el.selectText(current)` and then `el.type(new)`.
- `el.type` accepts Japanese without an IME; do not expect `InvalidKey`.
- Leave the clipboard to the user; when it must be used, read it first and write it back afterwards.
- Read state with `win.ax()` and `win.screenshot()`, which take no focus; `ax()` truncates near 800 nodes, so collapse expandable panels before reading and poll for busy text instead of sleeping.
- Only canvas-only UIs, native menus, security prompts, Space switches, and Screen Sharing need focus: say focus will be taken for a few seconds, get a yes, and finish the job in one call.

## Inline SVG figures

OMP rasterizes fenced `svg` blocks and `read <path>.svg:img` with a standalone renderer that never receives the terminal theme.
The showme skill's theme-variable contract breaks here: `fill="var(--fg)"`, `var(--muted)`, `var(--surface)`, `var(--accent)`, and `var(--c1)` through `var(--c6)` stay unresolved and render black.
On a Catppuccin Mocha terminal that is black on a dark background, so the figure looks empty.
Bare `currentColor` is also black unless the SVG itself sets `color`.

Use explicit hex colors for OMP figures, even though showme forbids them for web clients:

- Read `DOTFILES_CATPPUCCIN_FLAVOUR` (`latte`, `frappe`, `macchiato`, or `mocha`; default `mocha`) and take values from the showme palette table. Never assume Mocha blindly.
- Paint the canvas or a bounded card with `base` or `mantle`, and use `text` for primary labels, `subtext0` for secondary text, and `surface1`/`overlay0` for borders. OMP composites transparent pixels onto the terminal background, so transparent artwork can pass `:img` QA on white and still vanish in the TUI.
- Use accent colors only for meaning: `--c1`-style series become explicit `blue`, `green`, `mauve`, and so on. Do not use gradients, glows, or shadows.
- Keep primary body text at least 22 px, secondary lines at least 20 px, and titles at least 32 px on a 1200 px canvas; scale those proportions for other widths. CJK and Latin mixed labels need the same minimum.
- Size the root `width` to the pane's pixel width when it is known; OMP never upscales a narrower SVG. When it is unknown, 1200 px is a safe default.
- Follow every other showme SVG rule: `viewBox`, `role="img"`, `<title>`/`<desc>`, explicit root width and height, one visual idea, no scripts, animation, `foreignObject`, external fonts, images, or `href`.
- QA with the same path the TUI uses: write the file, then `read <file>.svg:img`, and inspect the rendered raster for black-on-black text, clipped labels, missing arrowheads, and unreadable sizes. Re-render after the last edit.
- Minimal palettes. Mocha: base `#1e1e2e`, mantle `#181825`, text `#cdd6f4`, subtext0 `#a6adc8`, surface1 `#45475a`, overlay0 `#6c7086`, blue `#89b4fa`, green `#a6e3a1`, yellow `#f9e2af`, red `#f38ba8`, mauve `#cba6f7`, teal `#94e2d5`. Latte: base `#eff1f5`, mantle `#e6e9ef`, text `#4c4f69`, subtext0 `#6c6f85`, surface1 `#bcc0cc`, overlay0 `#9ca0b0`, blue `#1e66f5`, green `#40a02b`, yellow `#df8e1d`, red `#d20f39`, mauve `#8839ef`, teal `#179299`.
