## Make global `Regex.replace` consistent across PCRE2 versions

Global `Regex.replace` now produces the same results across all supported PCRE2 versions, matching `Regex.matches`.

Previously, with PCRE2 10.46 and earlier, a global replace with a pattern that can match an empty string alongside `\G`, `RegexAnchored`, or a backtracking verb such as `(*COMMIT)` could continue replacing after an empty match instead of stopping.
