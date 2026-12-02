## Fix `Match` memory safety after disposal and garbage collection

Previously, the garbage collector could collect a `Regex` while a `Match` from it was still in use, causing reads of freed memory. A `Match` now keeps its `Regex` alive while the `Match` is in use.

Calling `Match` methods after `Match.dispose()` or `Regex.dispose()` no longer crashes or reads freed memory. `size()`, `start_pos()`, `end_pos()`, and `end_pos_exclusive()` keep their values, `apply` and `find` raise an error, and `groups()` returns an empty array.
