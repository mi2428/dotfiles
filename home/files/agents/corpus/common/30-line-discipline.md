## Match the file's existing line discipline

Some files keep one sentence per line and never hard-wrap; others wrap at a fixed column.
Read the surrounding lines before writing and copy that discipline exactly.

- Never hard-wrap a block you append to a file whose lines are unwrapped; where each sentence or bullet occupies one line, yours must too.
- Keep a bullet on one line when the file does so, however long it becomes; the file's convention, not the editor's column, decides.
- Never reflow or re-wrap lines you did not author, even while adding next to them.
- In a mixed file, follow the nearest block you are extending.
