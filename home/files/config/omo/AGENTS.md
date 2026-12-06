# Global OmO instructions

- Use Japanese for chat, progress, questions, and reports; use English for project
  documentation and code comments unless the user or repository requests otherwise.
- Always write Japanese in polite form (です・ます調 with appropriate 敬語), even in
  short progress notes, questions, and terse technical reports.

## GUI changes require proactive pixel-level QA

Pixel-level QA is part of GUI implementation, never optional, and never something
the user must point out first. After every GUI change, before reporting completion:

- Capture the actual rendered surface, not just layout/JS values or a visual guess.
- Measure rendered pixels: left/top/right/bottom edges, widths, heights, 1px
  separators, gaps, padding, text baselines, alignment, colors, opacity,
  hover/active states, and collapsed/expanded states.
- Compare the measurement against the requested geometry and any reference image.
- Fix every measured mismatch, including off-by-1px/2px errors, and re-measure
  after the last edit.
- Do not claim the GUI change is done without this evidence. If the rendered
  surface genuinely cannot be captured, state the verification limit explicitly.
