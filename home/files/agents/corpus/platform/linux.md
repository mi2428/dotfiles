## Scratch space: never leave garbage on tmpfs

`/tmp` and `/run/user/<uid>` are RAM-backed (tmpfs), so every byte left there is memory the machine cannot reclaim.
Accumulated build trees from finished runs have caused real memory pressure, so treat both as volatile hand-off space rather than storage.

- Put the task's scratch root on disk, not in RAM: `export TMPDIR=$HOME/.cache/ai-tmp/<run-id>` (or `/var/tmp/<run-id>`), created once with `mkdir -p` at the start of the run.
- Delete that root when its node, chapter, or run finishes: `rm -rf "$TMPDIR"`.
- Treat a node that ends without cleaning up as an incomplete node.
- Never create `/tmp/<name>`, `/tmp/<name>-rN`, `cargo target` dirs, mdBook outputs, or screenshot and evidence images directly under `/tmp` or `/run/user/<uid>`; `mktemp -d` honors `TMPDIR`, so set it first.
- Keep anything that must survive the run in the project (an `editorial/` or assets directory) or under `$XDG_STATE_HOME`, never on tmpfs.
- Assume nothing in `/tmp` survives the day: a host watchdog deletes unreferenced directories after 30 minutes and unreferenced files after 1 hour, evidence included.
