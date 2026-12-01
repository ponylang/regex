use @pcre2_get_ovector_count_8[U32](match_data: Pointer[_Match] tag)
use @pcre2_get_ovector_pointer_8[Pointer[USize]](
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

class Match
  """
  Contains match data for a combination of a regex and a subject.
  """
  var _match: Pointer[_Match]
  let _subject: ByteSeq
  let _size: U32

  new _create(subject: ByteSeq, m: Pointer[_Match]) =>
    """
    Store a match, a subject, and a size.
    """
    _match = m
    _subject = subject
    _size = @pcre2_get_ovector_count_8(m)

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
    _ovector(0)

  fun end_pos(): USize =>
    """
    Returns the byte offset in the subject of the last byte of the match.
    For an empty match, the result is `start_pos() - 1`, which wraps to
    `USize.max_value()` when the match is at offset 0. For a match that can be
    empty, `end_pos_exclusive()` gives the end without wrapping.
    """
    var len = USize(0)
    @pcre2_substring_length_bynumber_8(_match, U32(0), addressof len)
    start_pos() + (len - 1)

  fun end_pos_exclusive(): USize =>
    """
    Returns the byte offset in the subject where the match ends. The match is
    the bytes from `start_pos()` up to, but not including,
    `end_pos_exclusive()`, so for an empty match the two are equal.

    For a pattern that uses `\K` inside a lookaround, `end_pos_exclusive()` can
    be less than `start_pos()`. Use `apply(0)?.size()` for the length of the
    match, not the difference of the two offsets.
    """
    _ovector(1)

  fun _ovector(i: USize): USize =>
    """
    Returns entry `i` of the match's offset vector. Entry 0 is the start of
    the match and entry 1 is the byte after its end.
    """
    try
      Array[USize].from_cpointer(@pcre2_get_ovector_pointer_8(_match), 2)(i)?
    else
      _Unreachable()
      0
    end

  fun apply[A: (ByteSeq iso & ResizableSeq[U8] iso) = String iso](
    i: U32): A^ ?
  =>
    """
    Returns a capture by number. Raises an error if the index is out of bounds.
    """
    if i >= _size then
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
    out.truncate(len)
    out

  fun find[A: (ByteSeq iso & ResizableSeq[U8] iso) = String iso]
    (name: String box): A^ ?
  =>
    """
    Returns a capture by name. Raises an error if the named capture does not
    exist.
    """
    var len = USize(0)
    let rc =
      @pcre2_substring_length_byname_8(
        _match, name.cstring(), addressof len)

    if rc != 0 then
      error
    end

    len = len + 1
    let out = recover A(len) end
    len = out.space()

    @pcre2_substring_copy_byname_8(
      _match, name.cstring(), out.cpointer(), addressof len)
    out.truncate(len)
    out

  fun groups(): Array[String] iso^ =>
    """
    Returns all of the captured subgroups. Groups that failed to capture
    anything will contain the empty string.
    """
    let res = recover Array[String] end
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
    res

  fun ref dispose() =>
    """
    Free the underlying PCRE2 data.
    """
    if not _match.is_null() then
      @pcre2_match_data_free_8(_match)
      _match = Pointer[_Match]
    end

  fun _final() =>
    """
    Free the underlying PCRE2 data.
    """
    if not _match.is_null() then
      @pcre2_match_data_free_8(_match)
    end
