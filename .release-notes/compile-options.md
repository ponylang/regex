## Add compile options to `Regex.create`

`Regex.create` takes a new `options` parameter that changes how the pattern is compiled. Existing calls such as `Regex(pattern)?` and `Regex(pattern, false)?` do not change.

```pony
// Caseless matching
let r = Regex(pattern where options = [RegexCaseless])?

// Require that the whole subject matches
let number = Regex("\\d+" where options = [RegexAnchored; RegexEndAnchored])?
number == "42"   // true
number == "42\n" // false
```

There are five options. `RegexCaseless`, `RegexMultiline` and `RegexDotAll` set the same modes as the inline settings `(?i)`, `(?m)` and `(?s)`, but they also work for a pattern that starts with a setting such as `(*UCP)`, where an added `(?i)` does not compile. `RegexAnchored` works like `\G(?:...)` around the whole pattern, and `RegexEndAnchored` makes a match end at the end of the subject. Together they require that the whole subject matches, which `^...$` does not, because `$` also matches before a newline at the end.

A pattern compiled with `RegexEndAnchored` always uses PCRE2's interpreter, not JIT, because PCRE2's JIT can give wrong results for `(*ACCEPT)` with that option.

The library now requires PCRE2 10.35 or later.
