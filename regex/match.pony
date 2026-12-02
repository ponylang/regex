use @pcre2_get_ovector_count_8[U32](match_data: Pointer[_Match] tag)
use @pcre2_get_ovector_pointer_8[NullablePointer[_OvectorPair] box](
  match_data: Pointer[_Match] tag)
use @pcre2_substring_length_bynumber_8[I32](match_data: Pointer[_Match] tag,
  number: U32, length: Pointer[USize])
use @pcre2_substring_copy_bynumber_8[I32](match_data: Pointer[_Match] tag,
  number: U32, buffer: Pointer[U8] tag, buf_len: Pointer[USize])
use @pcre2_substring_length_byname_8[I32](match_data: Pointer[_Match] tag,
  name: Pointer[U8] tag, length: Pointer[USize])
use @pcre2_substring_copy_byname_8[I32](match_data: Pointer[_Match] tag,
  name: Pointer[U8] tag, buffer: Pointer[U8] tag, buf_len: Pointer[USize])

primitive _Match

struct _OvectorPair
  """
  First pair (`ovector[0]`, `ovector[1]`) from `pcre2_get_ovector_pointer_8`.
  Layout must match `PCRE2_SIZE[2]` (`start`, then `finish`, no extra fields);
  changing the layout yields wrong offsets or out-of-bounds reads.
  """
  var start: USize = 0
  var finish: USize = 0

primitive _Ovector
  """
  Reads the match start and exclusive end offsets from a match data block's
  offset vector. Requires `m` to be non-null and to hold a successful match.
  """
  fun bounds(m: Pointer[_Match] tag): (USize, USize) =>
    try
      let ov = @pcre2_get_ovector_pointer_8(m)()?
      (ov.start, ov.finish)
    else
      _Unreachable()
      (0, 0)
    end

class Match
  """
  Contains match data for a combination of a regex and a subject.

  Each `Match` holds PCRE2 match data allocated outside the Pony heap. When
  you match in a loop (for example with `Regex.apply` or `Regex.matches`),
  call `dispose()` on each `Match` after you read it. `dispose()` frees the
  match data during the loop. Without calling `dispose()`, the match data
  stays allocated until garbage collection runs after the current behavior
  ends.

  After `dispose()` is called on this `Match` or its `Regex`, `size()`,
  `start_pos()`, `end_pos()`, and `end_pos_exclusive()` keep their values,
  `apply` and `find` raise an error, and `groups()` returns an empty array.
  """
  let _regex: Regex box
  var _match: Pointer[_Match]
  let _subject: ByteSeq
  let _size: U32
  let _start_pos: USize
  let _end_pos: USize
  let _end_pos_exclusive: USize

  new _create(regex: Regex box, subject: ByteSeq, m: Pointer[_Match]) =>
    """
    Create a match for `regex` and `subject` from PCRE2 match data `m`.
    """
    _regex = regex
    _match = m
    _subject = subject
    _size = @pcre2_get_ovector_count_8(m)
    (let start, let finish) = _Ovector.bounds(m)
    _start_pos = start
    _end_pos_exclusive = finish
    var len = USize(0)
    @pcre2_substring_length_bynumber_8(m, U32(0), addressof len)
    _end_pos = start + (len - 1)

  fun size(): U32 =>
    """
    Returns the capture size of the match.
    """
    _size

  fun start_pos(): USize =>
    """
    Returns the byte offset in the subject of the first byte of the match, the
    text that `apply(0)` returns.
    """
    _start_pos

  fun end_pos(): USize =>
    """
    Returns the byte offset in the subject of the last byte of the match.
    For an empty match, the result is `start_pos() - 1`, which wraps to
    `USize.max_value()` when the match is at offset 0. For a match that can be
    empty, `end_pos_exclusive()` gives the end without wrapping.
    """
    _end_pos

  fun end_pos_exclusive(): USize =>
    """
    Returns the byte offset in the subject where the match ends. The match is
    the bytes from `start_pos()` up to, but not including,
    `end_pos_exclusive()`, so for an empty match the two are equal.

    For a pattern that uses `\K` inside a lookaround, `end_pos_exclusive()` can
    be less than `start_pos()`. Use `apply(0)?.size()` for the length of the
    match, not the difference of the two offsets.
    """
    _end_pos_exclusive

  fun _bounds(): (USize, USize) =>
    """
    Returns the match's start offset and exclusive end offset.
    """
    (_start_pos, _end_pos_exclusive)

  fun _unavailable(): Bool =>
    """
    Returns true when this match can no longer query PCRE2 because either this
    `Match` or its `Regex` has been disposed.
    """
    _match.is_null() or _regex._disposed()

  fun apply[A: (ByteSeq iso & ResizableSeq[U8] iso) = String iso](
    i: U32): A^ ?
  =>
    """
    Returns a capture by number. Raises an error if the index is out of bounds,
    the group did not participate in the match, or this `Match` or its `Regex`
    has been disposed.
    """
    if _unavailable() or (i >= _size) then
      error
    end

    var len = USize(0)
    var rc = @pcre2_substring_length_bynumber_8(_match, i, addressof len)
    if rc != 0 then error end
    len = len + 1

    let out = recover A(len) end
    len = out.space()
    rc =
      @pcre2_substring_copy_bynumber_8(
        _match, i, out.cpointer(), addressof len)
    if rc != 0 then error end
    _set_capture_size[A](consume out, len)?

  fun find[A: (ByteSeq iso & ResizableSeq[U8] iso) = String iso]
    (name: String box): A^ ?
  =>
    """
    Returns a capture by name. Raises an error if the named capture does not
    exist or did not participate in the match, or if this `Match` or its
    `Regex` has been disposed.
    """
    if _unavailable() or name.contains("\0") then
      error
    end

    let c_name = name.cstring()
    var len = USize(0)
    let rc = @pcre2_substring_length_byname_8(_match, c_name, addressof len)

    if rc != 0 then
      error
    end

    len = len + 1
    let out = recover A(len) end
    len = out.space()

    let rc2 =
      @pcre2_substring_copy_byname_8(
        _match, c_name, out.cpointer(), addressof len)
    if rc2 != 0 then error end
    _set_capture_size[A](consume out, len)?

  fun tag _set_capture_size[A: (ByteSeq iso & ResizableSeq[U8] iso)](
    out: A, len: USize): A^ ?
  =>
    """
    Set the length of a newly populated capture buffer to `len` and return it.
    Requires `len <= out.space()` to preserve the populated bytes.
    """
    // String.truncate grows and null-terminates; Array.truncate only shrinks.
    iftype A <: String iso then
      recover
        let s: String ref = consume out
        s .> truncate(len)
      end
    elseif A <: Array[U8] iso then
      recover
        let a: Array[U8] ref = consume out
        a .> undefined(len)
      end
    else
      // Unreachable: ponyc rejects _Unreachable() in this iftype else branch.
      error
    end

  fun groups(): Array[String] iso^ =>
    """
    Returns all of the captured subgroups. Groups that failed to capture
    anything contain the empty string. Returns an empty array if this `Match`
    or its `Regex` has been disposed.
    """
    let res = recover Array[String] end
    if not _unavailable() then
      var i: U32 = 1
      while i < _size do
        try
          let g: String = apply(i)?
          res.push(g)
        else
          res.push("")
        end
        i = i + 1
      end
    end
    res

  fun ref dispose() =>
    """
    Free the underlying PCRE2 match data immediately. Calling `dispose()` more
    than once is safe. After `dispose()`, `size()`, `start_pos()`, `end_pos()`,
    and `end_pos_exclusive()` keep their values, `apply` and `find` raise an
    error, and `groups()` returns an empty array.
    """
    if not _match.is_null() then
      @pcre2_match_data_free_8(_match)
      _match = Pointer[_Match]
    end

  fun _disposed(): Bool =>
    _match.is_null()

  fun _final() =>
    """
    Free the underlying PCRE2 data.
    """
    if not _match.is_null() then
      @pcre2_match_data_free_8(_match)
    end
