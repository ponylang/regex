# Examples

Each subdirectory is a self-contained Pony program demonstrating a different part of the regex library. Ordered from simplest to most involved.

## [simple-example](simple-example/)

Checks strings against a pattern with `==` and `!=`, prints the text and positions of a match, and reads two capture groups. Demonstrates `Regex.eq`, `Regex.ne`, `Regex.apply`, `Match.apply`, `Match.start_pos` and `Match.end_pos`. Start here if you're new to the library.

## [compile-options](compile-options/)

Checks that a whole string is a number with `RegexAnchored` and `RegexEndAnchored`, finds heading lines with `RegexMultiline` and `Regex.matches`, builds the options from run-time flags inside `recover val`, and breaks a string into tokens with `RegexAnchored` and `Regex.matches`. The tokenizer compares `Match.end_pos_exclusive()` of the last match with the subject size, because iteration ends at the first offset where no match starts, and it reports no error.

## [escape-literal](escape-literal/)

Escapes untrusted text for literal matching with `RegexEscape.pattern`. Demonstrates whole-subject literal matching with `RegexAnchored` and `RegexEndAnchored`, case-insensitive literal search with `RegexCaseless`, embedding escaped text in anchored and `(?x)` patterns, and wrapping a non-empty escaped literal in `(?:...)` before applying a quantifier.
