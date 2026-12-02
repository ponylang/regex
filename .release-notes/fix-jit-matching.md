## Fix `(*NO_JIT)` matching, JIT UTF-8 and offset checks, and slow `matches` and `split`

Patterns that use `(*NO_JIT)` now match when `jit` is `true`. Previously, `eq`, `ne`, `apply`, `matches`, and `split` treated those patterns as non-matching when JIT was available and `jit` was `true`.

When `jit` is `true`, matching now rejects invalid UTF-8 subjects and out-of-range or mid-character offsets instead of returning wrong matches, reading past the subject, or crashing. JIT and non-JIT matching now reject the same invalid inputs.

`Regex.matches` and `Regex.split` previously took quadratic time on long subjects with many matches when JIT was disabled or unavailable (such as on Windows). They no longer slow down quadratically as the number of matches grows.
