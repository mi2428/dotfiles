---
description: Explain the current topic as terminal ASCII or an explicit HTML visual
---

Use the `showme` skill.

Choose terminal ASCII unless the request explicitly asks for HTML, a rich report, or a browser view.
HTML requests must produce an HTML artifact under `${TMPDIR:-/tmp}` and open it in terminal-browser.
In the Herdr app (`HC_TERMINAL_ID`), split with `herdr-app do pane.split` and start terminal-browser inside the new pane; never use terminal-browser `--split` there.
In the Herdr 0.9 TUI (`HERDR_ENV` or `HERDR_PANE_ID`), use `herdr pane split` and start terminal-browser inside the new pane.
When `$HOME/brain` exists, save or update an Obsidian note before replying.
Never write the HTML artifact into `$HOME/brain`; the note is the durable record, not a duplicate of the page.
Match `DOTFILES_CATPPUCCIN_FLAVOUR`; a Latte workspace must use a light Latte page.
Never end an HTML or rich request with only a terminal explanation.

Focus on this optional request when supplied:

$ARGUMENTS

Treat blank arguments as a request to visualize the current discussion in the terminal.
