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

      if r == "1234" then
        env.out.print("1234 is a series of numbers")
      end

      if r != "Not a number" then
        env.out.print("'Not a number' is not a series of numbers")
      end

      let matched = r("There are 02 numbers in here.")?
      env.out.print(matched(0)? + " was matched")
      env.out.print("The match started at " + matched.start_pos().string())
      env.out.print("The match ended at " + matched.end_pos().string())
    end

    try
      let r = Regex("(\\d+)?\\.(\\d+)?")?
      let matched = r("123.456")?
      env.out.print(matched(0)? + " was matched")
      env.out.print("The first match was " + matched(1)?)
      env.out.print("The second match was " + matched(2)?)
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
  match_data: Pointer[_Match], mcontext: Pointer[U8])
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
  fun err_jit_stacklimit(): I32 => -46        // PCRE2_ERROR_JIT_STACKLIMIT
  fun err_no_memory(): I32 => -48             // PCRE2_ERROR_NOMEMORY
  fun unset(): USize => USize.max_value()     // PCRE2_UNSET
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
      from.cpointer(),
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
    m: Pointer[_Match],
    subject: ByteSeq box,
    offset: USize,
    options: U32)
    : (I32, U32)
  =>
    """
    Run `pattern` against `subject` into `m`, retrying without JIT if matching
    hits the JIT stack limit. Returns the PCRE2 result code and the match
    options actually used. Requires `pattern` and `m` to be non-null.
    """
    let rc =
      @pcre2_match_8(
        pattern,
        subject.cpointer(),
        subject.size(),
        offset,
        options,
        m,
        Pointer[U8])
    if rc == _PCRE2.err_jit_stacklimit() then
      let fallback = options or _PCRE2.no_jit()
      let rc2 =
        @pcre2_match_8(
          pattern,
          subject.cpointer(),
          subject.size(),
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
    m: Pointer[_Match],
    subject: ByteSeq box,
    offset: USize,
    match_opts: U32,
    val_ptr: Pointer[U8] tag,
    val_size: USize,
    rep_buf: String ref)
    : Bool
  =>
    """
    Expand a replacement string for an existing match in `m` into `rep_buf`.
    Returns true on success with `rep_buf` holding the expanded bytes, or false
    on error. Requires `match_opts` to equal the options used to produce `m`.
    """
    let sub_opts =
      match_opts or
      _PCRE2.substitute_matched() or
      _PCRE2.substitute_replacement_only() or
      _PCRE2.substitute_overflow_length()

    rep_buf.truncate(0)
    let cap = rep_buf.space()
    var rep_len = cap
    var rc =
      @pcre2_substitute_8(
        pattern,
        subject.cpointer(),
        subject.size(),
        offset,
        sub_opts,
        m,
        Pointer[U8],
        val_ptr,
        val_size,
        rep_buf.cpointer(),
        addressof rep_len)

    if (rc == _PCRE2.err_no_memory()) and
      (rep_len > cap) and
      (rep_len != _PCRE2.unset())
    then
      rep_buf.reserve(rep_len)
      rep_buf.truncate(0)
      rep_len = rep_buf.space()
      rc =
        @pcre2_substitute_8(
          pattern,
          subject.cpointer(),
          subject.size(),
          offset,
          sub_opts,
          m,
          Pointer[U8],
          val_ptr,
          val_size,
          rep_buf.cpointer(),
          addressof rep_len)
    end

    if rc <= 0 then
      return false
    end

    rep_buf.truncate(rep_len)
    true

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

  fun matches(subject: String): MatchIterator =>
    """
    Creates a match iterator from the regular expression that will iterate
    over the supplied subject returning matches.

    The iterator returns empty matches too. After an empty match, the next
    match cannot be another empty match at the same offset. The matches are
    undefined for a pattern that uses `\K` inside a lookaround.

    The `RegexAnchored` and `RegexEndAnchored` options apply to every search
    that the iterator makes. Each search after the first starts where the
    previous match ended.

    When you iterate over many matches, call `dispose()` on each `Match` after
    you read it. `dispose()` frees the PCRE2 match data during the loop.
    Without calling `dispose()`, the match data stays allocated until garbage
    collection runs after the current behavior ends. `MatchIterator` prefetches
    one `Match` ahead, so use `Regex.apply` when you need only the first match.
    """
    MatchIterator(this, subject)

  fun eq(subject: ByteSeq box): Bool =>
    """
    Return true on a successful match, false otherwise. The search starts at
    the start of the subject.
    """
    try
      let m = _match(subject, 0, 0)?
      @pcre2_match_data_free_8(m)
      true
    else
      false
    end

  fun ne(subject: ByteSeq box): Bool =>
    """
    Return false on a successful match, true otherwise. The search starts at
    the start of the subject.
    """
    not eq(subject)

  fun apply(subject: ByteSeq, offset: USize = 0): Match^ ? =>
    """
    Match the supplied string, starting at the given offset. Returns a Match
    object that can give precise match details. Raises an error if there is no
    match.

    When you match in a loop, call `dispose()` on each `Match` after you read
    it. `dispose()` frees the PCRE2 match data during the loop. Without calling
    `dispose()`, the match data stays allocated until garbage collection runs
    after the current behavior ends.
    """
    let m = _match(subject, offset, U32(0))?
    Match._create(this, subject, m)

  fun replace[A: (ResizableSeq[U8] iso & ByteSeq iso) = String iso](
    subject: ByteSeq,
    value: ByteSeq box,
    offset: USize = 0,
    global: Bool = false)
    : A^ ?
  =>
    """
    Perform a match on the subject, starting at the given offset, and create
    a new string using the value as a replacement for what was matched. Raise
    an error if there is no match.

    The `RegexAnchored` and `RegexEndAnchored` options apply to the search,
    and to each search of a global replace. In a global replace, after an empty
    match the next search starts at the same offset and cannot match an empty
    string there. After a non-empty match, the next search starts where the
    previous match ended.
    """
    if _pattern.is_null() then
      error
    end

    if global then
      return _replace_global[A](subject, value, offset)?
    end

    var opt = U32(0)
    var len = subject.size().max(64)
    let out = recover A(len) end
    len = out.space()
    var rc = I32(0)

    while true do
      rc =
        @pcre2_substitute_8(
          _pattern,
          subject.cpointer(),
          subject.size(),
          offset,
          opt,
          Pointer[_Match],
          Pointer[U8],
          value.cpointer(),
          value.size(),
          out.cpointer(),
          addressof len)

      if (rc == _PCRE2.err_jit_stacklimit()) and
        ((opt and _PCRE2.no_jit()) == 0)
      then
        opt = opt or _PCRE2.no_jit()
        // pcre2_substitute_8 overwrites len on error; restore buffer capacity.
        len = out.space()
      elseif rc == _PCRE2.err_no_memory() then
        len = out.space() * 2
        out.reserve(len)
        len = out.space()
      else
        break
      end
    end

    if rc <= 0 then
      error
    end

    out.truncate(len)
    out

  fun _replace_global[A: (ResizableSeq[U8] iso & ByteSeq iso) = String iso](
    subject: ByteSeq,
    value: ByteSeq box,
    offset: USize)
    : A^ ?
  =>
    let pattern: Pointer[_Pattern] tag = _pattern
    let val_ptr = value.cpointer()
    let val_size = value.size()

    recover
      let m = @pcre2_match_data_create_from_pattern_8(pattern, Pointer[U8])
      if m.is_null() then
        error
      end

      let out = A(subject.size().max(64))
      let rep_buf = String((val_size + 1).max(64))
      var copy_from: USize = 0
      var attempt_off = offset
      var match_opts = U32(0)
      var matched = false
      var failed = false

      while true do
        (let rc, let used_opts) =
          _PCRE2Match.match_into(pattern, m, subject, attempt_off, match_opts)
        if rc == _PCRE2.err_nomatch() then
          break
        elseif rc <= 0 then
          failed = true
          break
        end

        (let match_start, let match_end) = _Ovector.bounds(m)
        if (match_start < copy_from) or (match_start > match_end) then
          failed = true
          break
        end

        let expanded =
          _PCRE2Match.expand_replacement(
            pattern,
            m,
            subject,
            attempt_off,
            used_opts,
            val_ptr,
            val_size,
            rep_buf)
        if not expanded then
          failed = true
          break
        end

        matched = true
        out.append(subject, copy_from, match_start - copy_from)
        out.append(rep_buf)
        copy_from = match_end

        (let more, let next_off, let next_opts) =
          _NextMatchStep(subject, attempt_off, match_start, match_end)
        if not more then
          break
        end
        attempt_off = next_off
        match_opts = next_opts or _PCRE2.no_utf_check()
      end

      @pcre2_match_data_free_8(m)
      if failed or (not matched) then
        error
      end

      out.append(subject, copy_from, subject.size() - copy_from)
      out
    end

  fun split(subject: String, offset: USize = 0): Array[String] iso^ ? =>
    """
    Split subject by non-empty occurrences of this pattern, returning a list
    of the substrings.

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
      error
    end

    let out = recover Array[String] end
    var off = offset

    if off < subject.size() then
      let m = @pcre2_match_data_create_from_pattern_8(_pattern, Pointer[U8])
      if m.is_null() then
        error
      end

      var opts = _PCRE2.not_empty()
      while off < subject.size() do
        if _match_into(m, subject, off, opts) <= 0 then
          out.push(subject.substring(off.isize()))
          break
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
    end

    out

  fun index(name: String box): USize ? =>
    """
    Returns the 1-based capture index for `name`, matching `Match.apply` (where
    `0` is the whole match) rather than 0-based `Match.groups`. Raises an error
    if no capture has that name, if more than one capture index has that name
    (for example under `(?J)`), or after `dispose`.
    """
    if _pattern.is_null() or name.contains("\0") then
      error
    end

    let rc = @pcre2_substring_number_from_name_8(_pattern, name.cstring())

    if rc < 0 then
      error
    end

    rc.usize()

  fun ref dispose() =>
    """
    Free the underlying PCRE2 data. After `dispose()`, existing `Match` objects
    from this `Regex` keep their `size()`, `start_pos()`, `end_pos()`, and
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
    m: Pointer[_Match],
    subject: ByteSeq box,
    offset: USize,
    options: U32)
    : I32
  =>
    """
    Run the pattern against `subject` into an existing match data block.
    Requires `_pattern` and `m` to be non-null.
    """
    _PCRE2Match.match_into(_pattern, m, subject, offset, options)._1

  fun _match(subject: ByteSeq box, offset: USize, options: U32)
    : Pointer[_Match] ?
  =>
    """
    Match the subject and keep the capture results. Raises an error if there
    is no match.
    """
    if _pattern.is_null() then
      error
    end

    let m = @pcre2_match_data_create_from_pattern_8(_pattern, Pointer[U8])
    if m.is_null() then
      error
    end

    if _match_into(m, subject, offset, options) <= 0 then
      @pcre2_match_data_free_8(m)
      error
    end
    m

  fun _final() =>
    """
    Free the underlying PCRE2 data.
    """
    if not _pattern.is_null() then
      @pcre2_code_free_8(_pattern)
    end
