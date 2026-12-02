## Return union types for match, replace, and index errors

`Regex` methods no longer collapse PCRE2 matching, replacement, and lookup failures into "no match" or bare Pony errors. Instead, they return explicit union types so callers can tell a normal non-match apart from a failure such as hitting a backtracking limit, passing an invalid UTF-8 subject, passing an invalid offset, or calling a method on a disposed `Regex`.

Previously, `Regex.eq` returned `false`, `Regex.apply` and `Regex.replace` raised a bare `error`, `Regex.matches` stopped early without signaling failure, and `Regex.split` returned the rest of the subject as a single piece whenever PCRE2 failed to finish a match. For example, matching `^(?:(a+)+b|a+c)` against 40 `a` characters followed by `c` exceeded PCRE2's match limit and reported no match even though the second alternative matches.

This is a breaking change with the following public API changes:

- Removed `Regex.eq` and `Regex.ne` (`==` and `!=`). Use `Regex.has_match(subject, offset)` instead, which returns `(Bool | RegexMatchError)`.
- `Regex.apply(subject, offset)` is no longer partial and returns `(Match | RegexNoMatch | RegexMatchError)`.
- `Regex.matches(subject, offset)` now accepts `ByteSeq` and an optional `offset: USize = 0`, and returns a lazy `MatchIterator` implementing `Iterator[(Match | RegexMatchError)]`. `MatchIterator.has_next` now requires `ref` (matching `Iterator.has_next`) and returns `true` when a `RegexMatchError` is pending. Do not use `has_next()` alone as a match check. `itertools.Iter` combinators also receive `RegexMatchError` values. `MatchIterator.create` has been removed; call `Regex.matches` instead.
- `Regex.split(subject, offset)` is no longer partial, accepts `String box`, and returns `(Array[String] iso^ | RegexMatchError)`. Passing an `offset` past the end of `subject` now returns `RegexInvalidOffset` instead of an empty array (while `offset == subject.size()` still returns an empty array).
- `Regex.replace[A](subject, value, offset, global)` (where `A` defaults to `String iso`) is no longer partial, accepts `ByteSeq box` for `subject`, and returns `(A^ | RegexNoMatch | RegexReplaceError)`. When a match occurs, `replace` returns `RegexInvalidReplacement` if `value` contains invalid UTF-8, invalid `$` syntax, or an invalid or unset capture reference.
- `Regex.index(name)` is no longer partial and returns `(USize | RegexIndexError)`.
- Added the `RegexNoMatch` primitive and the error primitives `RegexDisposed`, `RegexInvalidOffset`, `RegexInvalidUtf8`, `RegexLimitExceeded`, `RegexEngineError`, `RegexInvalidReplacement`, `RegexCaptureNotFound`, and `RegexDuplicateCaptureName`, grouped by the type aliases `RegexMatchError`, `RegexReplaceError`, and `RegexIndexError`.

Always match union results with `match \exhaustive\` so errors are handled explicitly. For `split` and `replace`, match inline (`match \exhaustive\ r.replace(...)`) or consume a local binding (`match \exhaustive\ consume res`), because the success value is `iso^`; the success arm can bind `val`, `ref`, or `iso`.

```pony
// Before
if r == subject then
  env.out.print("matched")
end

// After
match \exhaustive\ r.has_match(subject)
| true => env.out.print("matched")
| false => env.out.print("no match")
| let _: RegexMatchError => env.out.print("match error")
end
```

```pony
// Before
try
  let m = r(subject)?
  env.out.print(m(0)?)
  m.dispose()
end

// After
match \exhaustive\ r(subject)
| let m: Match =>
  try env.out.print(m(0)?) end
  m.dispose()
| RegexNoMatch => env.out.print("no match")
| let _: RegexMatchError => env.out.print("match error")
end
```

```pony
// Before
for m in MatchIterator(r, subject, offset) do
  try env.out.print(m(0)?) end
  m.dispose()
end

// After
for item in r.matches(subject, offset) do
  match \exhaustive\ item
  | let m: Match =>
    try env.out.print(m(0)?) end
    m.dispose()
  | let _: RegexMatchError =>
    env.out.print("match error")
    break
  end
end
```

```pony
// Before
try
  let parts: Array[String] val = r.split(subject)?
  env.out.print(parts.size().string())
end

// After
match \exhaustive\ r.split(subject)
| let parts: Array[String] val =>
  env.out.print(parts.size().string())
| let _: RegexMatchError =>
  env.out.print("split error")
end
```

```pony
// Before
try
  let replaced: String = r.replace(subject, replacement)?
  env.out.print(replaced)
end

// After
match \exhaustive\ r.replace(subject, replacement)
| let replaced: String =>
  env.out.print(replaced)
| RegexNoMatch =>
  env.out.print("no match")
| let _: RegexReplaceError =>
  env.out.print("replace error")
end
```

```pony
// Before
try
  let idx = r.index("name")?
  env.out.print(idx.string())
end

// After
match \exhaustive\ r.index("name")
| let idx: USize =>
  env.out.print(idx.string())
| let _: RegexIndexError =>
  env.out.print("index error")
end
```
