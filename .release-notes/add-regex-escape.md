## Add `RegexEscape.pattern` to escape literal text for patterns

`RegexEscape.pattern` escapes arbitrary text so a `Regex` matches it literally, either as a whole pattern or embedded inside a larger pattern.

Previously, the library had no safe way to match user-supplied text literally. Wrapping untrusted text in `\Q...\E` breaks when the text contains `\E`: `\E` ends the quote early, and PCRE2 parses the remaining text as pattern syntax.

```pony
use "regex"

let exact = Regex(
  RegexEscape.pattern(user_text)
  where options = [RegexAnchored; RegexEndAnchored])?

let prefixed = Regex("\\A" + RegexEscape.pattern(prefix) + "\\d+\\z")?
```

`RegexEscape.pattern` works with every `RegexCompileOption` and under `(?x)` and `(?xx)`. It produces valid UTF-8 from valid UTF-8 input, keeps invalid UTF-8 invalid so `Regex.create` rejects the result, and never returns raw NUL bytes. Use `RegexEscape.pattern` for `Regex` patterns only, not for `Regex.replace` replacement strings.
