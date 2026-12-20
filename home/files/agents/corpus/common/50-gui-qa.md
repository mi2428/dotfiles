## GUI changes require proactive pixel-level QA

Pixel-level QA is part of GUI implementation, never optional, and never something the user must point out first.
After every GUI change, complete the following before reporting completion:

- Capture the actual rendered surface, not just layout/JS values or a visual guess.
- Measure rendered pixels: left/top/right/bottom edges, widths, heights, 1px separators, gaps, padding, text baselines, alignment, colors, opacity, hover/active states, and collapsed/expanded states.
- Compare the measurement against the requested geometry and any reference image.
- Fix every measured mismatch, including off-by-1px/2px errors, and re-measure after the last edit.
- Do not claim the GUI change is done without this evidence.
- If the rendered surface genuinely cannot be captured, state the verification limit explicitly.
