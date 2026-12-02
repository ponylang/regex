## Fix JIT stack limit failures on backtracking patterns

`Regex` matching and replacement no longer fail on backtracking patterns when `jit` is `true` and backtracking exceeds the JIT stack limit.

Previously, `eq`, `ne`, `apply`, `matches`, `split`, and `replace` treated subjects with around 1,000 repetitions as non-matching for patterns such as `(a|b)*c` and `^(\w+\s?)*$` when `jit` was `true`, even though the same calls matched when `jit` was `false`. These methods now return the same result whether `jit` is `true` or `false`.
