## Add `Match.end_pos_exclusive()`

`Match.end_pos_exclusive()` returns the byte offset in the subject where a match ends. The match is the bytes from `start_pos()` up to, but not including, `end_pos_exclusive()`. Use it instead of `end_pos()` when a match can be empty: `end_pos()` returns `start_pos() - 1` for an empty match, which wraps to `USize.max_value()` at offset 0.

```pony
let m = Regex("b+")?("abbc")?
m.start_pos()         // 1
m.end_pos_exclusive() // 3
m.end_pos()           // 2

let e = Regex("x?")?("ab")?  // an empty match at offset 0
e.start_pos()         // 0
e.end_pos_exclusive() // 0
e.end_pos()           // USize.max_value()
```
