---
description: Explain the current topic with SVG by default, terminal ASCII when simple, and HTML only on request
---

Use the `showme` skill.

Use SVG for non-trivial visual explanations even when the user did not explicitly ask for SVG.
Use terminal ASCII for explicit ASCII, terminal, plain, simple, or text requests, a trivial table, or a short flow.
A short text table may accompany an SVG diagram; do not duplicate the same data.
SVG output must produce one inline `svg` block and a file under `${TMPDIR:-/tmp}`; do not open a browser pane.
HTML requests must produce an HTML artifact under `${TMPDIR:-/tmp}` and open it in terminal-browser.
In the Herdr app (`HC_TERMINAL_ID`), split with `herdr-app do pane.split` and start terminal-browser inside the new pane; never use terminal-browser `--split` there.
In the Herdr 0.9 TUI (`HERDR_ENV` or `HERDR_PANE_ID`), use `herdr pane split` and start terminal-browser inside the new pane.
When `$HOME/brain` exists, save or update an Obsidian note before replying.
Never write the SVG or HTML artifact into `$HOME/brain`; the note is the durable record, not a duplicate of the page.
Match `DOTFILES_CATPPUCCIN_FLAVOUR`; a Latte workspace must use a light Latte page.
Never end an SVG, HTML, or rich request with only a terminal explanation.

Focus on this optional request when supplied:

$ARGUMENTS

Treat blank arguments as a request to visualize the current discussion with the primary medium.
