"""
# Regex package

The Regex package provides support for Perl compatible regular expressions.

## Example program

```pony
use "regex"

actor Main
  new create(env: Env) =>
    try
      let r = Regex("\\d+")?

      match \exhaustive\ r.has_match("1234")
      | true => env.out.print("1234 is a series of numbers")
      | false => None
      | let _: RegexMatchError => env.out.print("match error")
      end

      match \exhaustive\ r.has_match("Not a number")
      | false => env.out.print("'Not a number' is not a series of numbers")
      | true => None
      | let _: RegexMatchError => env.out.print("match error")
      end

      match \exhaustive\ r("There are 02 numbers in here.")
      | let matched: Match =>
        try
          env.out.print(matched(0)? + " was matched")
          env.out.print("The match started at " + matched.start_pos().string())
          env.out.print("The match ended at " + matched.end_pos().string())
        end
        matched.dispose()
      | RegexNoMatch => None
      | let _: RegexMatchError => env.out.print("match error")
      end
    end

    try
      let r = Regex("(\\d+)?\\.(\\d+)?")?
      match \exhaustive\ r("123.456")
      | let matched: Match =>
        try
          env.out.print(matched(0)? + " was matched")
          env.out.print("The first match was " + matched(1)?)
          env.out.print("The second match was " + matched(2)?)
        end
        matched.dispose()
      | RegexNoMatch => None
      | let _: RegexMatchError => env.out.print("match error")
      end
    end
```

## Error handling

`Regex.has_match`, `Regex.apply`, `Regex.split`, `Regex.replace`, and
`Regex.index` return union types that separate normal outcomes from errors
(`RegexMatchError`, `RegexReplaceError`, `RegexIndexError`). `Regex.matches`
returns a `MatchIterator` that yields `(Match | RegexMatchError)`. Always match
these union values with `match \exhaustive\` so errors are handled explicitly
rather than silently falling through as `None`:

```pony
match \exhaustive\ r.replace(subject, replacement)
| let out: String => env.out.print(out)
| RegexNoMatch => env.out.print("no match")
| RegexInvalidReplacement => env.out.print("invalid replacement")
| let _: RegexMatchError => env.out.print("match error")
end
```

## Pattern options

PCRE2 reads inline settings inside a pattern: `(?i)` for caseless matching,
`(?m)` for multiline `^` and `$`, and `(?s)` for a `.` that matches a newline.
A setting applies from where it appears to the end of its group, so put
settings at the start of the pattern. A setting at the end of a pattern has
no effect.

To set a mode from outside the pattern, for example from a command-line flag,
pass options to `Regex.create`:

```pony
let r = Regex(pattern where options = [RegexCaseless; RegexMultiline])?
```

`Regex.create` takes the options as `val`. To build them from several flags,
create the array inside `recover val`:

```pony
let options: Array[RegexCompileOption] val =
  recover val
    let o = Array[RegexCompileOption]
    if ignore_case then o.push(RegexCaseless) end
    if multiline then o.push(RegexMultiline) end
    o
  end
let r = Regex(pattern where options = options)?
```

Options also work for a pattern that starts with a setting such as `(*UCP)` or
`(*CRLF)`. For example, a program can add `(*UCP)` in front of any pattern, to
make `\w`, `\d` and similar classes match by Unicode properties, and then pass
`RegexCaseless`. Adding `(?i)` in front of a pattern that starts with such a
setting does not work: the pattern then fails to compile, because those
settings must come at the very start of the pattern.

There is no option for `(?x)` or `(?U)`. `(?x)` changes what white space and
`#` mean, and `(?U)` swaps greedy and lazy repeats, so do not add them to a
pattern you did not write.

To require that a whole subject matches, use both `RegexAnchored` and
`RegexEndAnchored`. `^...$` is not enough: it also accepts a subject with a
newline at the end, and so does `\A...\Z`. In a pattern, `\z` matches only
at the very end of the subject.

## Escaping literal text

Use `RegexEscape.pattern` to match untrusted or run-time text literally, or to
embed literal text inside a larger pattern. Do not wrap untrusted text in
`\Q...\E`: any `\E` in the input ends the quote early, and PCRE2 parses the
remaining text as pattern syntax.

```pony
let literal = Regex(
  RegexEscape.pattern(user_text)
  where options = [RegexAnchored; RegexEndAnchored])?

let prefixed = Regex("\\A" + RegexEscape.pattern(prefix) + "\\d+\\z")?
```

`RegexEscape.pattern` escapes for `Regex` patterns only, not for `Regex.replace`
replacement strings.
"""

use "lib:pcre2-8"

use @pcre2_compile_8[Pointer[_Pattern]](
  pattern: Pointer[U8] tag, size: USize, options: U32,
  errcode: Pointer[I32] tag, offset: Pointer[USize],
  ccontext: Pointer[_CompileContext] tag)
// Caller must pass a pointer matching the queried info type.
use @pcre2_pattern_info_8[I32](
  code: Pointer[_Pattern] tag, what: U32, where_to: Pointer[None])
use @pcre2_compile_context_create_8[Pointer[_CompileContext]](
  gcontext: Pointer[U8])
use @pcre2_set_compile_extra_options_8[I32](
  ccontext: Pointer[_CompileContext] tag, extra_options: U32)
use @pcre2_compile_context_free_8[None](
  ccontext: Pointer[_CompileContext] tag)
use @pcre2_jit_compile_8[I32](
  code: Pointer[_Pattern] tag, options: U32)
use @pcre2_code_free_8[None](
  code: Pointer[_Pattern] tag)
use @pcre2_match_data_create_from_pattern_8[Pointer[_Match]](
  code: Pointer[_Pattern] tag, gcontext: Pointer[U8])
use @pcre2_match_8[I32](
  code: Pointer[_Pattern] tag, subject: Pointer[U8] tag,
  s_length: USize, offset: USize, options: U32,
  match_data: Pointer[_Match] tag, mcontext: Pointer[U8])
use @pcre2_match_data_free_8[None](
  data: Pointer[_Match] tag)
use @pcre2_substitute_8[I32](
  code: Pointer[_Pattern] tag, subject: Pointer[U8] tag,
  length: USize, offset: USize, options: U32,
  match_data: Pointer[_Match] tag, mcontext: Pointer[U8],
  replacement: Pointer[U8] tag, rlength: USize,
  out_buffer: Pointer[U8] tag,
  out_length_size: Pointer[USize])
use @pcre2_substring_number_from_name_8[I32](
  code: Pointer[_Pattern] tag, name: Pointer[U8] tag)
use @memcpy[Pointer[U8]](
  dst: Pointer[U8] tag, src: Pointer[U8] tag, n: USize)

primitive _Pattern
primitive _CompileContext

primitive _PCRE2
  fun utf(): U32 => 0x00080000                // PCRE2_UTF
  fun never_backslash_c(): U32 => 0x00100000  // PCRE2_NEVER_BACKSLASH_C
  fun jit_complete(): U32 => 0x00000001       // PCRE2_JIT_COMPLETE
  fun not_empty(): U32 => 0x00000004          // PCRE2_NOTEMPTY
  fun not_empty_atstart(): U32 => 0x00000008  // PCRE2_NOTEMPTY_ATSTART
  fun no_jit(): U32 => 0x00002000             // PCRE2_NO_JIT
  fun no_utf_check(): U32 => 0x40000000       // PCRE2_NO_UTF_CHECK
  fun err_nomatch(): I32 => -1                // PCRE2_ERROR_NOMATCH
  fun err_utf8_err1(): I32 => -3              // PCRE2_ERROR_UTF8_ERR1
  fun err_utf8_err21(): I32 => -23            // PCRE2_ERROR_UTF8_ERR21
  fun err_badoffset(): I32 => -33             // PCRE2_ERROR_BADOFFSET
  fun err_badreplacement(): I32 => -35        // PCRE2_ERROR_BADREPLACEMENT
  fun err_badutfoffset(): I32 => -36          // PCRE2_ERROR_BADUTFOFFSET
  fun err_jit_stacklimit(): I32 => -46        // PCRE2_ERROR_JIT_STACKLIMIT
  fun err_matchlimit(): I32 => -47            // PCRE2_ERROR_MATCHLIMIT
  fun err_no_memory(): I32 => -48             // PCRE2_ERROR_NOMEMORY
  fun err_nosubstring(): I32 => -49           // PCRE2_ERROR_NOSUBSTRING
  fun err_nouniquesubstring(): I32 => -50     // PCRE2_ERROR_NOUNIQUESUBSTRING
  fun err_depthlimit(): I32 => -53            // PCRE2_ERROR_DEPTHLIMIT
  fun err_unavailable(): I32 => -54           // PCRE2_ERROR_UNAVAILABLE
  fun err_unset(): I32 => -55                 // PCRE2_ERROR_UNSET
  fun err_badrepescape(): I32 => -57          // PCRE2_ERROR_BADREPESCAPE
  fun err_repmissingbrace(): I32 => -58       // PCRE2_ERROR_REPMISSINGBRACE
  fun err_badsubstitution(): I32 => -59       // PCRE2_ERROR_BADSUBSTITUTION
  fun err_toomanyreplace(): I32 => -61        // PCRE2_ERROR_TOOMANYREPLACE
  fun err_heaplimit(): I32 => -63             // PCRE2_ERROR_HEAPLIMIT
  fun err_replacecase(): I32 => -69           // PCRE2_ERROR_REPLACECASE
  fun err_toolargereplace(): I32 => -70       // PCRE2_ERROR_TOOLARGEREPLACE
  fun info_argoptions(): U32 => 1             // PCRE2_INFO_ARGOPTIONS
  fun info_jitsize(): U32 => 10               // PCRE2_INFO_JITSIZE

  fun substitute_overflow_length(): U32 =>
    0x00001000 // PCRE2_SUBSTITUTE_OVERFLOW_LENGTH

  fun substitute_matched(): U32 =>
    0x00010000 // PCRE2_SUBSTITUTE_MATCHED

  fun substitute_replacement_only(): U32 =>
    0x00020000 // PCRE2_SUBSTITUTE_REPLACEMENT_ONLY

  fun extra_allow_lookaround_bsk(): U32 =>
    0x00000040 // PCRE2_EXTRA_ALLOW_LOOKAROUND_BSK

primitive _NonNullPtr
  fun apply(seq: ByteSeq box): Pointer[U8] tag =>
    """
    Returns a non-null C pointer for `seq`. PCRE2 10.35–10.39 rejects
    `(NULL, 0)` with `PCRE2_ERROR_NULL`, whereas Pony's empty `Array[U8]` and
    `Array`-backed empty `String` have a null `cpointer()`.
    """
    let p = seq.cpointer()
    if p.is_null() then "".cpointer() else p end

primitive _SubjectPtrAt
  fun apply(subject: ByteSeq box, offset: USize): Pointer[U8] tag =>
    """
    Returns a C pointer to byte `offset` of `subject`, for a copy of at most
    `subject.size() - offset` bytes from there. When no bytes remain, returns
    `subject.cpointer()`, which can be null: `cpointer_at(subject.size())` can
    raise, and `_AppendBytes` skips a copy of 0 bytes without using its
    pointer.
    """
    if offset >= subject.size() then
      subject.cpointer()
    else
      try
        subject.cpointer_at(offset)?
      else
        _Unreachable()
        subject.cpointer()
      end
    end

primitive _StringMaxSpace
  """
  Maximum `space()` that `String.reserve` can satisfy. `String.reserve` caps
  its allocation at `USize.max_value() - 1` and reserves one byte for the
  trailing NUL terminator.
  """
  fun apply(): USize => USize.max_value() - 2

primitive _AppendBytes
  fun apply[A: (ResizableSeq[U8] iso & ByteSeq iso)](
    out: A,
    src: Pointer[U8] tag,
    len: USize)
    : (A^ | RegexEngineError)
  =>
    _triple[A](consume out, src, len, Pointer[U8], 0, Pointer[U8], 0)

  fun pair[A: (ResizableSeq[U8] iso & ByteSeq iso)](
    out: A,
    src1: Pointer[U8] tag,
    len1: USize,
    src2: Pointer[U8] tag,
    len2: USize)
    : (A^ | RegexEngineError)
  =>
    _triple[A](consume out, src1, len1, src2, len2, Pointer[U8], 0)

  fun from_triple[A: (ResizableSeq[U8] iso & ByteSeq iso)](
    src1: Pointer[U8] tag,
    len1: USize,
    src2: Pointer[U8] tag,
    len2: USize,
    src3: Pointer[U8] tag,
    len3: USize)
    : (A^ | RegexEngineError)
  =>
    (let add12, let ov1) = len1.addc(len2)
    (let total, let ov2) = add12.addc(len3)
    if ov1 or ov2 then
      return RegexEngineError
    end
    iftype A <: String iso then
      if total > _StringMaxSpace() then
        return RegexEngineError
      end
    end
    _triple[A](recover A(total) end, src1, len1, src2, len2, src3, len3)

  fun _triple[A: (ResizableSeq[U8] iso & ByteSeq iso)](
    out: A,
    src1: Pointer[U8] tag,
    len1: USize,
    src2: Pointer[U8] tag,
    len2: USize,
    src3: Pointer[U8] tag,
    len3: USize)
    : (A^ | RegexEngineError)
  =>
    (let add12, let ov1) = len1.addc(len2)
    (let add_len, let ov2) = add12.addc(len3)
    if ov1 or ov2 then
      return RegexEngineError
    end
    if add_len == 0 then
      return consume out
    end
    iftype A <: String iso then
      recover
        let s: String ref = consume out
        let cur = s.size()
        (let next_len, let ov3) = cur.addc(add_len)
        if ov3 or (next_len > _StringMaxSpace()) then
          return RegexEngineError
        end
        if s.space() < next_len then
          s.reserve(next_len)
          s.truncate(cur)
          if s.space() < next_len then return RegexEngineError end
        end
        try
          if len1 > 0 then @memcpy(s.cpointer_at(cur)?, src1, len1) end
          if len2 > 0 then @memcpy(s.cpointer_at(cur + len1)?, src2, len2) end
          if len3 > 0 then
            @memcpy(s.cpointer_at(cur + len1 + len2)?, src3, len3)
          end
        else
          // Each copied offset is below next_len <= space(), so none raises.
          _Unreachable()
        end
        s .> truncate(next_len)
      end
    elseif A <: Array[U8] iso then
      recover
        let a: Array[U8] ref = consume out
        let cur = a.size()
        (let next_len, let ov3) = cur.addc(add_len)
        if ov3 then return RegexEngineError end
        if a.space() < next_len then
          a.reserve(next_len)
          if a.space() < next_len then return RegexEngineError end
        end
        try
          if len1 > 0 then @memcpy(a.cpointer_at(cur)?, src1, len1) end
          if len2 > 0 then @memcpy(a.cpointer_at(cur + len1)?, src2, len2) end
          if len3 > 0 then
            @memcpy(a.cpointer_at(cur + len1 + len2)?, src3, len3)
          end
        else
          // Each copied offset is below next_len <= space(), so none raises.
          _Unreachable()
        end
        a .> undefined(next_len)
      end
    else
      // Unreachable: ponyc rejects _Unreachable() in this iftype else branch.
      RegexEngineError
    end

primitive _ReplacementLiteral
primitive _ReplacementTemplate
primitive _ReplacementInvalidUtf8

type _ReplacementKind is
  ( _ReplacementLiteral
  | _ReplacementTemplate
  | _ReplacementInvalidUtf8 )

primitive _ScanReplacement
  fun apply(value: ByteSeq box): _ReplacementKind =>
    """
    Classify `value` using RFC 3629 UTF-8 rules. Returns `_ReplacementLiteral`
    for valid UTF-8 with no `$`, `_ReplacementTemplate` when valid UTF-8
    precedes the first `$` (bytes from `$` onward are not validated), or
    `_ReplacementInvalidUtf8` when invalid UTF-8 appears before any `$`.
    """
    match \exhaustive\ value
    | let s: String box => _scan[String box](s)
    | let a: Array[U8] box => _scan[Array[U8] box](a)
    end

  fun _scan[S: ReadSeq[U8] box](value: S): _ReplacementKind =>
    let len = value.size()
    var i: USize = 0
    try
      while i < len do
        let b0 = value(i)?
        if b0 < 0x80 then
          if b0 == '$' then
            return _ReplacementTemplate
          end
          i = i + 1
        elseif (b0 >= 0xC2) and (b0 <= 0xDF) then
          if (len - i) < 2 then return _ReplacementInvalidUtf8 end
          let b1 = value(i + 1)?
          if (b1 and 0xC0) != 0x80 then return _ReplacementInvalidUtf8 end
          i = i + 2
        elseif (b0 >= 0xE0) and (b0 <= 0xEF) then
          if (len - i) < 3 then return _ReplacementInvalidUtf8 end
          let b1 = value(i + 1)?
          let b2 = value(i + 2)?
          if ((b1 and 0xC0) != 0x80) or ((b2 and 0xC0) != 0x80) then
            return _ReplacementInvalidUtf8
          end
          if (b0 == 0xE0) and (b1 < 0xA0) then
            return _ReplacementInvalidUtf8
          end
          if (b0 == 0xED) and (b1 > 0x9F) then
            return _ReplacementInvalidUtf8
          end
          i = i + 3
        elseif (b0 >= 0xF0) and (b0 <= 0xF4) then
          if (len - i) < 4 then return _ReplacementInvalidUtf8 end
          let b1 = value(i + 1)?
          let b2 = value(i + 2)?
          let b3 = value(i + 3)?
          if ((b1 and 0xC0) != 0x80) or
            ((b2 and 0xC0) != 0x80) or
            ((b3 and 0xC0) != 0x80)
          then
            return _ReplacementInvalidUtf8
          end
          if (b0 == 0xF0) and (b1 < 0x90) then
            return _ReplacementInvalidUtf8
          end
          if (b0 == 0xF4) and (b1 > 0x8F) then
            return _ReplacementInvalidUtf8
          end
          i = i + 4
        else
          return _ReplacementInvalidUtf8
        end
      end
      _ReplacementLiteral
    else
      _Unreachable()
      _ReplacementInvalidUtf8
    end

primitive _Compile
  fun apply(
    from: ByteSeq box,
    compile_options: U32,
    ccontext: Pointer[_CompileContext] tag = Pointer[_CompileContext])
    : Pointer[_Pattern]
  =>
    """
    Compile `from` in UTF mode, apply `compile_options`, and reject `\C`.
    Returns a null pointer for an invalid pattern.
    """
    var err: I32 = 0
    var erroffset: USize = 0
    @pcre2_compile_8(
      _NonNullPtr(from),
      from.size(),
      _PCRE2.utf() or _PCRE2.never_backslash_c() or compile_options,
      addressof err,
      addressof erroffset,
      ccontext)

primitive _NextCharBoundary
  fun apply(subject: ByteSeq box, offset: USize): USize =>
    """
    Returns the first offset after `offset` that is the start of a UTF-8
    character or is at or past the end of the subject. For an `offset` at
    the end of the subject, the result is one past the end.
    """
    var i = offset + 1
    try
      while (i < subject.size()) and ((subject(i)? and 0xC0) == 0x80) do
        i = i + 1
      end
    end
    i

primitive _NextMatchStep
  fun apply(
    subject: ByteSeq box,
    attempt_start: USize,
    match_start: USize,
    match_end: USize)
    : (Bool, USize, U32)
  =>
    """
    Computes where the attempt after a match from `attempt_start` with bounds
    `match_start` and `match_end` starts, following `pcre2_next_match()` from
    PCRE2 10.47. Returns whether there is a next attempt, its offset, and its
    options. One difference: when `\K` inside a lookaround makes `match_end`
    equal `attempt_start` while `match_start` differs, `_NextMatchStep` moves
    on by one character, where `pcre2_next_match()` moves over a whole `\r\n`
    under the CRLF, ANY, and ANYCRLF newline conventions.
    """
    if (match_start != attempt_start) and (match_end == attempt_start) then
      // `\K` inside a lookaround can report a match that does not start at its
      // attempt but ends there. Move on by one character to make progress.
      ( attempt_start < subject.size()
      , _NextCharBoundary(subject, attempt_start)
      , 0 )
    elseif match_start == match_end then
      (match_end < subject.size(), match_end, _PCRE2.not_empty_atstart())
    else
      (true, match_end, 0)
    end

primitive _PCRE2Match
  fun match_into(
    pattern: Pointer[_Pattern] tag,
    m: Pointer[_Match] tag,
    subj_ptr: Pointer[U8] tag,
    subj_size: USize,
    offset: USize,
    options: U32)
    : (I32, U32)
  =>
    """
    Run `pattern` against `(subj_ptr, subj_size)` into `m`, retrying without
    JIT if matching hits the JIT stack limit. Returns the PCRE2 result code and
    the match options actually used. Requires `pattern`, `m`, and `subj_ptr` to
    be non-null.
    """
    let rc =
      @pcre2_match_8(
        pattern,
        subj_ptr,
        subj_size,
        offset,
        options,
        m,
        Pointer[U8])
    if rc == _PCRE2.err_jit_stacklimit() then
      let fallback = options or _PCRE2.no_jit()
      let rc2 =
        @pcre2_match_8(
          pattern,
          subj_ptr,
          subj_size,
          offset,
          fallback,
          m,
          Pointer[U8])
      (rc2, fallback)
    else
      (rc, options)
    end

  fun expand_replacement(
    pattern: Pointer[_Pattern] tag,
    m: Pointer[_Match] tag,
    subj_ptr: Pointer[U8] tag,
    subj_size: USize,
    offset: USize,
    match_opts: U32,
    val_ptr: Pointer[U8] tag,
    val_size: USize,
    rep_buf: String ref)
    : I32
  =>
    """
    Expand a replacement string for an existing match in `m` into `rep_buf`.
    Returns the PCRE2 result code (`> 0` on success with `rep_buf` holding the
    expanded bytes, `<= 0` on error). Requires `match_opts` to equal the
    options used to produce `m`, and requires `(val_ptr, val_size)` to be valid
    UTF-8 when `match_opts` includes `_PCRE2.no_utf_check()`.
    """
    let sub_opts =
      match_opts or
      _PCRE2.substitute_matched() or
      _PCRE2.substitute_replacement_only() or
      _PCRE2.substitute_overflow_length()

    rep_buf.truncate(0)
    // truncate(0) null-terminates rep_buf, so its allocation is space() + 1
    // bytes, leaving room for PCRE2's NUL terminator.
    let cap = rep_buf.space() + 1
    var rep_len = cap
    var rc =
      @pcre2_substitute_8(
        pattern,
        subj_ptr,
        subj_size,
        offset,
        sub_opts,
        m,
        Pointer[U8],
        val_ptr,
        val_size,
        rep_buf.cpointer(),
        addressof rep_len)

    // On internal OOM, PCRE2 sets rep_len to PCRE2_UNSET (USize.max_value()).
    // The _StringMaxSpace() bound excludes PCRE2_UNSET and oversized outputs.
    if (rc == _PCRE2.err_no_memory()) and
      (rep_len > cap) and
      ((rep_len - 1) <= _StringMaxSpace())
    then
      rep_buf.reserve(rep_len - 1)
      rep_buf.truncate(0)
      if (rep_buf.space() + 1) < rep_len then
        return _PCRE2.err_no_memory()
      end
      rep_len = rep_buf.space() + 1
      rc =
        @pcre2_substitute_8(
          pattern,
          subj_ptr,
          subj_size,
          offset,
          sub_opts,
          m,
          Pointer[U8],
          val_ptr,
          val_size,
          rep_buf.cpointer(),
          addressof rep_len)
    end

    if rc > 0 then
      rep_buf.truncate(rep_len)
    else
      rep_buf.truncate(0)
    end

    rc

class Regex
  """
  A perl compatible regular expression. This uses the PCRE2 library, and
  attempts to enable JIT matching whenever possible.
  """
  var _pattern: Pointer[_Pattern]

  new create(
    from: ByteSeq box,
    jit: Bool = true,
    options: ReadSeq[RegexCompileOption] val = [])
    ?
  =>
    """
    Compile a regular expression. Raises an error for an invalid expression.

    `Regex.create` always compiles the pattern in UTF mode. It raises an error
    when a pattern is not valid UTF-8 or uses `\C`, whatever the options.

    `options` changes how the pattern is compiled. See `RegexCompileOption`.
    Neither the order of the options nor a repeated option has any effect. A
    pattern that compiles without options can fail to compile with them:
    `RegexCaseless` can make a long pattern too large for PCRE2 to compile.
    """
    let bits = _CompileOptions.bits(options)
    _pattern = _Compile(from, bits)

    if _pattern.is_null() then
      error
    end

    // PCRE2's JIT does not follow the documented (*ACCEPT) rule for
    // PCRE2_ENDANCHORED, so such a pattern always uses the interpreter.
    let end_anchored = (bits and RegexEndAnchored._bits()) != 0
    if jit and (not end_anchored) then
      @pcre2_jit_compile_8(_pattern, _PCRE2.jit_complete())
    end

  new _create_allow_lookaround_bsk(from: ByteSeq box, jit: Bool) ? =>
    """
    Compile a regular expression that may use `\K` inside a lookaround.
    PCRE2 10.38 and later reject such a pattern unless a compile context sets
    PCRE2_EXTRA_ALLOW_LOOKAROUND_BSK. PCRE2 10.30 to 10.37 accept the pattern
    but reject that option, so the context is used only when a plain compile
    fails.
    """
    _pattern = _Compile(from, 0)

    if _pattern.is_null() then
      let ccontext = @pcre2_compile_context_create_8(Pointer[U8])
      if not ccontext.is_null() then
        @pcre2_set_compile_extra_options_8(
          ccontext, _PCRE2.extra_allow_lookaround_bsk())
        _pattern = _Compile(from, 0, ccontext)
        @pcre2_compile_context_free_8(ccontext)
      end
    end

    if _pattern.is_null() then
      error
    end

    if jit then
      @pcre2_jit_compile_8(_pattern, _PCRE2.jit_complete())
    end

  new _create_with_ccontext(
    from: ByteSeq box,
    jit: Bool,
    ccontext: Pointer[_CompileContext] tag)
    ?
  =>
    """
    Compile a regular expression with a caller-supplied compile context.
    """
    _pattern = _Compile(from, 0, ccontext)

    if _pattern.is_null() then
      error
    end

    if jit then
      @pcre2_jit_compile_8(_pattern, _PCRE2.jit_complete())
    end

  fun matches(subject: ByteSeq, offset: USize = 0): MatchIterator =>
    """
    Creates a lazy match iterator over `subject`, starting the first search at
    `offset`. No search runs until `has_next()` or `next()` is called.

    The iterator yields each `Match` or a `RegexMatchError` if matching fails,
    then ends. Match each item with `match \exhaustive\` so errors are not
    ignored. `itertools.Iter` combinators also receive `RegexMatchError` values
    from this iterator.

    The iterator returns empty matches too. After an empty match, the next
    match cannot be another empty match at the same offset. The matches are
    undefined for a pattern that uses `\K` inside a lookaround.

    The `RegexAnchored` and `RegexEndAnchored` options apply to every search
    that the iterator makes. Each search after the first starts where the
    previous match ended.

    PCRE2 validates UTF-8 from `offset` to the end of `subject`, plus any
    preceding characters reached by lookbehind assertions, on the first search,
    and skips UTF-8 re-validation on later matches. Use `matches` instead of
    calling `apply` in a loop when finding many matches in a long subject.

    When you iterate over many matches, call `dispose()` on each `Match` after
    you read it. `dispose()` frees the PCRE2 match data during the loop.
    Without calling `dispose()`, the match data stays allocated until garbage
    collection runs after the current behavior ends.
    """
    MatchIterator._create(this, subject, offset)

  fun has_match(subject: ByteSeq box, offset: USize = 0)
    : (Bool | RegexMatchError)
  =>
    """
    Search `subject` starting at `offset` and return `true` if the pattern
    matches, `false` if it does not match, or a `RegexMatchError` if matching
    fails.

    Always match the result with `match \exhaustive\`: a non-exhaustive `match`
    silently evaluates to `None` on errors. Do not write
    `if r.has_match(s) is true then`, which treats every `RegexMatchError` as
    `false`.

    PCRE2 validates UTF-8 from `offset` to the end of `subject`, plus any
    preceding characters reached by lookbehind assertions, on each call. When
    searching for multiple matches in a long subject, use `matches` or `split`
    to avoid re-validating the remaining tail on every step.
    """
    if _pattern.is_null() then
      return RegexDisposed
    end

    let m = @pcre2_match_data_create_from_pattern_8(_pattern, Pointer[U8])
    if m.is_null() then
      return RegexEngineError
    end

    let rc = _match_into(m, subject, offset, 0)
    @pcre2_match_data_free_8(m)
    if rc > 0 then
      true
    elseif rc == _PCRE2.err_nomatch() then
      false
    else
      _ClassifyMatchError(rc)
    end

  fun apply(subject: ByteSeq, offset: USize = 0)
    : (Match | RegexNoMatch | RegexMatchError)
  =>
    """
    Match `subject` starting at `offset`. Returns a `Match` on success,
    `RegexNoMatch` if no match exists, or a `RegexMatchError` if matching
    fails.

    Always match the result with `match \exhaustive\` so errors are handled
    explicitly.

    PCRE2 validates UTF-8 from `offset` to the end of `subject`, plus any
    preceding characters reached by lookbehind assertions, on each call. When
    finding multiple matches in a long subject, use `matches` instead of
    calling `apply` in a loop.

    When you match in a loop, call `dispose()` on each `Match` after you read
    it. `dispose()` frees the PCRE2 match data during the loop. Without calling
    `dispose()`, the match data stays allocated until garbage collection runs
    after the current behavior ends.
    """
    _match_or_error(subject, offset, 0)

  fun replace[A: (ResizableSeq[U8] iso & ByteSeq iso) = String iso](
    subject: ByteSeq box,
    value: ByteSeq box,
    offset: USize = 0,
    global: Bool = false)
    : (A^ | RegexNoMatch | RegexReplaceError)
  =>
    """
    Match `subject` starting at `offset` and build a new sequence with `value`
    expanded as the replacement. Returns the replaced sequence on success,
    `RegexNoMatch` if no match exists, or a `RegexReplaceError` on failure.

    Always match the result inline with `match \exhaustive\ r.replace(...)` (or
    `match \exhaustive\ consume res` if bound to a local variable), because the
    returned `A^` is `iso^`; the success arm can bind the result as `val`,
    `ref`, or `iso`.

    `value` is validated and expanded only when a match occurs: if there is no
    match, `replace` returns `RegexNoMatch` without validating `value`. When a
    match occurs, `replace` returns `RegexInvalidReplacement` if `value`
    contains invalid UTF-8, invalid `$` substitution syntax, or an invalid or
    unset capture reference.

    PCRE2 validates subject UTF-8 from `offset` to the end of `subject`, plus
    any preceding characters reached by lookbehind assertions.

    The `RegexAnchored` and `RegexEndAnchored` options apply to the search,
    and to each search of a global replace. In a global replace, after an empty
    match the next search starts at the same offset and cannot match an empty
    string there. After a non-empty match, the next search starts where the
    previous match ended. The result is undefined for a pattern that uses `\K`
    inside a lookaround, and `replace` returns `RegexEngineError` if PCRE2
    reports inverted or backwards match bounds.
    """
    if _pattern.is_null() then
      return RegexDisposed
    end

    let m = @pcre2_match_data_create_from_pattern_8(_pattern, Pointer[U8])
    if m.is_null() then
      return RegexEngineError
    end

    let res = _replace_with[A](m, subject, value, offset, global)
    @pcre2_match_data_free_8(m)
    consume res

  fun _replace_with[A: (ResizableSeq[U8] iso & ByteSeq iso)](
    m: Pointer[_Match] tag,
    subject: ByteSeq box,
    value: ByteSeq box,
    offset: USize,
    global: Bool)
    : (A^ | RegexNoMatch | RegexReplaceError)
  =>
    // Match before validating or expanding value so replace returns
    // RegexInvalidUtf8 for invalid subject UTF-8 and RegexInvalidReplacement
    // for invalid replacement UTF-8.
    let subj_ptr = _NonNullPtr(subject)
    let subj_size = subject.size()
    (let rc1, let used_opts1) =
      _PCRE2Match.match_into(_pattern, m, subj_ptr, subj_size, offset, 0)
    if rc1 == _PCRE2.err_nomatch() then
      return RegexNoMatch
    elseif rc1 <= 0 then
      return _ClassifyMatchError(rc1)
    end

    (let match_start, let match_end) = _Ovector.bounds(m)
    if (match_start < offset) or (match_start > match_end) or
      (match_end > subj_size)
    then
      return RegexEngineError
    end

    let val_ptr = _NonNullPtr(value)
    let val_size = value.size()

    (let rep_ptr, let rep_size, let rep_buf: (String ref | None)) =
      match \exhaustive\ _ScanReplacement(value)
      | _ReplacementInvalidUtf8 =>
        return RegexInvalidReplacement
      | _ReplacementLiteral =>
        (val_ptr, val_size, None)
      | _ReplacementTemplate =>
        let buf = String(val_size.max(63))
        let expand_rc1 =
          _PCRE2Match.expand_replacement(
            _pattern,
            m,
            subj_ptr,
            subj_size,
            offset,
            used_opts1,
            val_ptr,
            val_size,
            buf)
        if expand_rc1 <= 0 then
          return _ClassifyReplaceError(expand_rc1)
        end
        (buf.cpointer(), buf.size(), buf)
      end

    if not global then
      return _AppendBytes.from_triple[A](
        subj_ptr,
        match_start,
        rep_ptr,
        rep_size,
        _SubjectPtrAt(subject, match_end),
        subj_size - match_end)
    end

    let base = subj_size - (match_end - match_start)
    (let est_len, let est_ov) = base.addc(rep_size)
    let first_cap = if est_ov then base else est_len end
    let init_cap = first_cap.max(subj_size).max(63)

    var out: A = recover A(init_cap) end
    out =
      match \exhaustive\ _AppendBytes.pair[A](
        consume out,
        subj_ptr,
        match_start,
        rep_ptr,
        rep_size)
      | let next_out: A => consume next_out
      | let e: RegexEngineError => return e
      end

    var copy_from = match_end
    (var more, var attempt_off, var match_opts) =
      _NextMatchStep(subject, offset, match_start, match_end)

    while more do
      (let rc, let used_opts) =
        _PCRE2Match.match_into(
          _pattern,
          m,
          subj_ptr,
          subj_size,
          attempt_off,
          match_opts or _PCRE2.no_utf_check())
      if rc == _PCRE2.err_nomatch() then
        break
      elseif rc <= 0 then
        return _ClassifyMatchError(rc)
      end

      (let ms, let me) = _Ovector.bounds(m)
      if (ms < copy_from) or (ms > me) or (me > subj_size) then
        return RegexEngineError
      end

      (let next_rep_ptr, let next_rep_size) =
        match \exhaustive\ rep_buf
        | let buf: String ref =>
          // The first expand_replacement call validated value without
          // PCRE2_NO_UTF_CHECK, so used_opts with PCRE2_NO_UTF_CHECK is safe.
          let expand_rc =
            _PCRE2Match.expand_replacement(
              _pattern,
              m,
              subj_ptr,
              subj_size,
              attempt_off,
              used_opts,
              val_ptr,
              val_size,
              buf)
          if expand_rc <= 0 then
            return _ClassifyReplaceError(expand_rc)
          end
          (buf.cpointer(), buf.size())
        | None =>
          (val_ptr, val_size)
        end

      out =
        match \exhaustive\ _AppendBytes.pair[A](
          consume out,
          _SubjectPtrAt(subject, copy_from),
          ms - copy_from,
          next_rep_ptr,
          next_rep_size)
        | let next_out: A => consume next_out
        | let e: RegexEngineError => return e
        end
      copy_from = me

      (more, attempt_off, match_opts) =
        _NextMatchStep(subject, attempt_off, ms, me)
    end

    _AppendBytes[A](
      consume out, _SubjectPtrAt(subject, copy_from), subj_size - copy_from)

  fun split(subject: String box, offset: USize = 0)
    : (Array[String] iso^ | RegexMatchError)
  =>
    """
    Split `subject` starting at `offset` by non-empty occurrences of this
    pattern. Returns the substrings on success or a `RegexMatchError` on
    failure.

    Always match the result inline with `match \exhaustive\ r.split(...)` (or
    `match \exhaustive\ consume res` if bound to a local variable), because the
    returned array is `iso^`; the success arm can bind `Array[String]` as
    `val`, `ref`, or `iso`.

    When `offset == subject.size()`, `split` returns an empty array without
    running a match or validating UTF-8 in `subject` (including bytes before
    `offset`). When `offset < subject.size()`, PCRE2 validates UTF-8 from
    `offset` to the end of `subject`, plus any preceding characters reached by
    lookbehind assertions.

    Each piece ends where a match starts. For a pattern that uses `\K`, that
    is the start of the reported match. An empty match is not used to split,
    including a match that `\K` makes empty. When the subject ends with a
    match, the result has no empty piece after it. The result is undefined for
    a pattern that uses `\K` inside a lookaround.

    The `RegexAnchored` and `RegexEndAnchored` options apply to every search
    that `split` makes. The first search starts at `offset`, and each search
    after the first starts where the previous match ended.
    """
    if _pattern.is_null() then
      return RegexDisposed
    end

    let subj_size = subject.size()
    if offset > subj_size then
      return RegexInvalidOffset
    end

    if offset == subj_size then
      return recover Array[String] end
    end

    let m = @pcre2_match_data_create_from_pattern_8(_pattern, Pointer[U8])
    if m.is_null() then
      return RegexEngineError
    end

    let subj_ptr = _NonNullPtr(subject)
    let out = recover Array[String] end
    var off = offset
    var opts = _PCRE2.not_empty()
    while off < subj_size do
      let rc =
        _PCRE2Match.match_into(_pattern, m, subj_ptr, subj_size, off, opts)._1
      if rc == _PCRE2.err_nomatch() then
        out.push(subject.substring(off.isize()))
        break
      elseif rc <= 0 then
        @pcre2_match_data_free_8(m)
        return _ClassifyMatchError(rc)
      end
      opts = _PCRE2.not_empty() or _PCRE2.no_utf_check()
      (let match_start, let match_end) = _Ovector.bounds(m)
      out.push(subject.substring(off.isize(), match_start.isize()))
      off =
        if match_end > off then
          match_end
        else
          _NextCharBoundary(subject, off)
        end
    end

    @pcre2_match_data_free_8(m)
    out

  fun index(name: String box): (USize | RegexIndexError) =>
    """
    Returns the 1-based capture index for `name`, matching `Match.apply` (where
    `0` is the whole match) rather than 0-based `Match.groups`. On failure,
    returns a `RegexIndexError`: `RegexDisposed` after `dispose()`,
    `RegexCaptureNotFound` if no capture has that name, or
    `RegexDuplicateCaptureName` if more than one capture index has that name
    (for example under `(?J)`).

    Always match the result with `match \exhaustive\` so errors are handled
    explicitly.
    """
    if _pattern.is_null() then
      return RegexDisposed
    end

    if name.contains("\0") then
      return RegexCaptureNotFound
    end

    let rc = @pcre2_substring_number_from_name_8(_pattern, name.cstring())
    if rc >= 0 then
      rc.usize()
    else
      _ClassifyIndexError(rc)
    end

  fun ref dispose() =>
    """
    Free the underlying PCRE2 data. After `dispose()`, calls to `has_match`,
    `apply`, `split`, `replace`, and `index` return `RegexDisposed`. Active
    `MatchIterator` instances, and iterators returned by later calls to
    `matches`, yield `RegexDisposed` and end, unless `has_next()` has already
    recorded another `RegexMatchError`. Existing `Match` objects from this
    `Regex` keep their `size()`, `start_pos()`, `end_pos()`, and
    `end_pos_exclusive()` values, raise an error from `apply` and `find`, and
    return an empty array from `groups()`.
    """
    if not _pattern.is_null() then
      @pcre2_code_free_8(_pattern)
      _pattern = Pointer[_Pattern]
    end

  fun _disposed(): Bool =>
    _pattern.is_null()

  fun _jit_active(): Bool =>
    """
    Returns true when PCRE2 compiled JIT code for this pattern, false otherwise
    (including after `dispose`).
    """
    var jit_size: USize = 0
    if not _pattern.is_null() then
      @pcre2_pattern_info_8(_pattern, _PCRE2.info_jitsize(), addressof jit_size)
    end
    jit_size > 0

  fun _arg_options(): U32 =>
    """
    Returns the options the pattern was compiled with. Returns 0 after
    `dispose`.
    """
    var options: U32 = 0
    if not _pattern.is_null() then
      @pcre2_pattern_info_8(
        _pattern, _PCRE2.info_argoptions(), addressof options)
    end
    options

  fun _match_into(
    m: Pointer[_Match] tag,
    subject: ByteSeq box,
    offset: USize,
    options: U32)
    : I32
  =>
    """
    Run the pattern against `subject` into an existing match data block.
    Requires `_pattern` and `m` to be non-null.
    """
    _PCRE2Match.match_into(
      _pattern, m, _NonNullPtr(subject), subject.size(), offset, options)._1

  fun _match_or_error(
    subject: ByteSeq,
    offset: USize,
    options: U32)
    : (Match | RegexNoMatch | RegexMatchError)
  =>
    if _pattern.is_null() then
      return RegexDisposed
    end

    let m = @pcre2_match_data_create_from_pattern_8(_pattern, Pointer[U8])
    if m.is_null() then
      return RegexEngineError
    end

    let rc = _match_into(m, subject, offset, options)
    if rc > 0 then
      Match._create(this, subject, m)
    elseif rc == _PCRE2.err_nomatch() then
      @pcre2_match_data_free_8(m)
      RegexNoMatch
    else
      @pcre2_match_data_free_8(m)
      _ClassifyMatchError(rc)
    end

  fun _final() =>
    """
    Free the underlying PCRE2 data.
    """
    if not _pattern.is_null() then
      @pcre2_code_free_8(_pattern)
    end
