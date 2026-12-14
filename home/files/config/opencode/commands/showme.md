---
description: Explain the current topic with SVG by default, terminal ASCII when simple, and a published report page for HTML while showme-docs is installed
---

Use the `showme` skill.
While the `showme-docs` skill is installed, HTML reports are pages on that skill's published site: write the page there, run `make publish`, and give the URL.
`調査して残して`, コードツアー, 設計レビュー, spike, あのとき調べた also go there.
Write a throwaway HTML artifact in `${TMPDIR:-/tmp}` only when the user explicitly asks for one, or when `showme-docs` is not installed.

Use SVG for non-trivial visual explanations even when the user did not explicitly ask for SVG.
Use terminal ASCII for explicit ASCII, terminal, plain, simple, or text requests, a trivial table, or a short flow.
A short text table may accompany an SVG diagram; do not duplicate the same data.
SVG output must produce one inline `svg` block and a file under `${TMPDIR:-/tmp}`; do not open a browser pane.
A throwaway HTML request (explicit, or without `showme-docs`) must produce an HTML artifact under `${TMPDIR:-/tmp}` and open it in terminal-browser.
In the Herdr app (`HC_TERMINAL_ID`), split with `herdr-app do pane.split` and start terminal-browser inside the new pane; never use terminal-browser `--split` there.
In the Herdr 0.9 TUI (`HERDR_ENV` or `HERDR_PANE_ID`), use `herdr pane split` and start terminal-browser inside the new pane.
For a quick answer, when `$HOME/brain` exists, save or update an Obsidian note before replying; never write the SVG or HTML artifact into `$HOME/brain`. A durable report follows `showme-docs` instead, where the page itself is the record.
Match `DOTFILES_CATPPUCCIN_FLAVOUR`; a Latte workspace must use a light Latte page.
Never end an SVG, HTML, or rich request with only a terminal explanation.

Focus on this optional request when supplied:

$ARGUMENTS

Treat blank arguments as a request to visualize the current discussion with the primary medium.
