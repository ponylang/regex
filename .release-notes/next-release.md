## Fix `matches` on empty matches, and match positions for patterns that use `\K`

Iterating over `Regex.matches` never ended once it reached an empty match, which patterns such as `a*`, `x?` and a multiline `^$` produce. The iterator now ends, and it reports each empty match once.

For a pattern that uses `\K`, `Match.start_pos()` returned the offset where PCRE2 began the match, not the start of the reported match. `end_pos()`, `matches` and `split` used that offset, so they gave wrong results, and iteration could resume inside a UTF-8 character. For example, `Regex("a\\Ka")?.matches("aaa")` returned two matches instead of one, and `Regex("a\\Kb")?.split("xaby")` returned `["x", "by"]` instead of `["xa", "y"]`. `start_pos()` and `end_pos()` now describe the reported match, for a `Match` from `matches` or from `Regex.apply`, and `matches` and `split` use those positions.

