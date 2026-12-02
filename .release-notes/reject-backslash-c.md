## Reject `\C` in regular expression patterns

`Regex.create` now raises an error when a pattern uses `\C`.

Previously, `\C` matched a single UTF-8 byte instead of a full character. On multi-byte UTF-8 subjects, a match could end inside a character. `Match.apply`, `Regex.split`, and `Regex.replace` then returned invalid UTF-8 strings. `Regex.matches` and `Regex.split` dropped later matches.

Replace `\C` with `.` to match one Unicode code point (add `RegexDotAll` or `(?s)` to include newlines). Use `\X` to match one extended grapheme cluster:

```pony
// Before: compiled and could split multi-byte UTF-8 characters.
// Now raises an error when compiling the pattern.
let r = Regex("\\C")?

// After: match one Unicode code point (including newlines).
let r = Regex("." where options = [RegexDotAll])?

// Or: match one extended grapheme cluster.
let r = Regex("\\X")?
```

`Regex.create` has no option to enable raw single-byte matching.
