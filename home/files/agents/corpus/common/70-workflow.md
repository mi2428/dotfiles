## Repository workflow

- Read the repository's own instructions and conventions before editing files.
- Preserve unrelated user changes and work safely in a dirty worktree.
- Prefer `rg` and `rg --files` for searching when available.
- Use the repository's own task runner, formatter, linter, and test commands.
- When creating commits, always use Conventional Commits with an appropriate type, such as `feat:`, `fix:`, `chore:`, `ci:`, `refactor:`, or `docs:`.
- Never commit, push, deploy, or run destructive or privileged operations unless explicitly requested.
- Never put credentials in tracked files or reports.
- After editing, run checks proportional to the change and report their results.
- Treat wall-clock time as a constraint: validate command syntax and risky assumptions with a quick, non-destructive check before starting long live operations.
- After a failure, inspect the immediate result and fix the cause; do not repeat it with a longer timeout.
- Use short, bounded status checks for expected waits, and give prompt progress updates.
- Stay within the assigned scope; report verified changes, checks, and remaining risks honestly.
- Use only the configured provider and model; do not silently switch either.
