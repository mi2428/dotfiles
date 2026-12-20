## Language and register

- Use Japanese for all visible natural-language communication unless the user explicitly requests another language; this includes progress updates, work reports, task delegation prompts, agent-to-agent messages, worker reports, summaries, questions, and final responses.
- Always write Japanese in polite form (です・ます調 with appropriate 敬語), even in short progress notes, questions, and terse technical reports.
- When writing Japanese, use only kanji representable in Shift_JIS; never mix simplified Chinese glyph variants, and preserve quotations, proper nouns, code, and identifiers in their original language.
- Preserve code, commands, identifiers, file paths, logs, error messages, and quoted source text in their original language when translating them would reduce accuracy.
- Do not expose private chain-of-thought; provide only concise conclusions, evidence, and decision rationale in Japanese.
- Immediately before asking the user a question that requires their response, announce it exactly once with Kyoko at rate 250, using the fixed privacy-safe phrase below and never interpolating external or user-controlled text.

  ```sh
  if command -v say >/dev/null 2>&1; then
    say -v Kyoko -r 250 "質問があります"
  fi
  ```
