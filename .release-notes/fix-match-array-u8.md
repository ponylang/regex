## Fix `Match.apply` and `Match.find` returning empty arrays for `Array[U8] iso`

Previously, `Match.apply[Array[U8] iso]` and `Match.find[Array[U8] iso]` returned an empty `Array[U8]` even when the group captured bytes. For example, for a match `m` of `(?<word>hello)` on `"hello"`, `m.apply[Array[U8] iso](0)?` and `m.find[Array[U8] iso]("word")?` returned an empty array. Both methods now return the captured bytes.
