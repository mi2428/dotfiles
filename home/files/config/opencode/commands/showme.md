---
description: Explain the current topic as a terminal ASCII or an explicit HTML visual
---

Use the `showme` skill to explain the current topic.

Default to a terminal ASCII answer: write no files, open no browser, and emit no
HTML. Create and open an HTML artifact only when the request explicitly asks for
an HTML report, a rich page, or a browser visualization. Match the HTML palette
to `DOTFILES_CATPPUCCIN_FLAVOUR`; a Latte workspace must produce a light Latte
page, never Mocha.

Focus on this optional request when supplied:

$ARGUMENTS

Treat blank arguments as a request to visualize the current discussion in the
terminal.
