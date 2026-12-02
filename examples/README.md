# Examples

Each subdirectory is a self-contained Pony program demonstrating a different part of the regex library. Ordered from simplest to most involved.

## [simple-example](simple-example/)

Checks strings against a pattern with `Regex.has_match`, prints the text and positions of a match, and reads two capture groups. Demonstrates `Regex.has_match`, `Regex.apply`, `Match.apply`, `Match.start_pos`, `Match.end_pos`, and `match \exhaustive\` over match outcomes and errors. Start here if you're new to the library.

## [compile-options](compile-options/)

Checks that a whole string is a number with `RegexAnchored` and `RegexEndAnchored`, finds heading lines with `RegexMultiline` and `Regex.matches`, builds the options from run-time flags inside `recover val`, and breaks a string into tokens with `RegexAnchored` and `Regex.matches`. The tokenizer compares `Match.end_pos_exclusive()` of the last match with the subject size, because iteration stops when no match starts at the next offset and yields a `RegexMatchError` only on a matching failure.

## [escape-literal](escape-literal/)

Escapes untrusted text for literal matching with `RegexEscape.pattern`. Demonstrates whole-subject literal matching with `RegexAnchored` and `RegexEndAnchored`, case-insensitive literal search with `RegexCaseless`, embedding escaped text in anchored and `(?x)` patterns, and wrapping a non-empty escaped literal in `(?:...)` before applying a quantifier.

## [error-handling](error-handling/)

Splits a string, replaces matches including a malformed replacement template, and looks up unique, missing, and duplicate capture names. Also tests a backtracking-limited pattern, an out-of-range offset, and a disposed `Regex`. Demonstrates `match \exhaustive\` over `Regex.split`, `Regex.replace`, `Regex.index`, and `Regex.has_match` results, triggering `RegexInvalidReplacement`, `RegexCaptureNotFound`, `RegexDuplicateCaptureName`, `RegexLimitExceeded`, `RegexInvalidOffset`, and `RegexDisposed`.
