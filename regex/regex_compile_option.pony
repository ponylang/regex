type RegexCompileOption is
  ( RegexCaseless
  | RegexMultiline
  | RegexDotAll
  | RegexAnchored
  | RegexEndAnchored )
  """
  An option that changes how `Regex.create` compiles a pattern.

  `RegexCaseless`, `RegexMultiline` and `RegexDotAll` set the mode that the
  pattern starts in, and a pattern can turn them off with an inline setting
  such as `(?-i)`.

  Neither the order of the options nor a repeated option has any effect.
  """

primitive RegexCaseless
  """
  Letters match in either case, the same as `(?i)` at the start of the
  pattern. Case folding uses Unicode rules, one character at a time. So `ß`
  does not match `SS`, but `k` also matches `K` (KELVIN SIGN) and `s` also
  matches `ſ` (LATIN SMALL LETTER LONG S). For an ASCII-only check, write
  both cases, such as `[A-Za-z]`, and do not use `RegexCaseless`.
  """
  fun _bits(): U32 => 0x00000008 // PCRE2_CASELESS

primitive RegexMultiline
  """
  `^` and `$` match at the start and end of each line, not only at the start
  and end of the subject, the same as `(?m)` at the start of the pattern.
  `\A`, `\Z` and `\z` are not affected.
  """
  fun _bits(): U32 => 0x00000400 // PCRE2_MULTILINE

primitive RegexDotAll
  """
  `.` matches any character, including a newline, the same as `(?s)` at the
  start of the pattern.
  """
  fun _bits(): U32 => 0x00000020 // PCRE2_DOTALL

primitive RegexAnchored
  """
  Each search works as if the whole pattern were wrapped in `\G(?:...)`, and
  `\G` matches at the offset where the search starts. This is not always the
  start of the subject: see `Regex.apply`, `Regex.matches`, `Regex.split`,
  `Regex.replace` and `MatchIterator.create` for where their searches start.

  To require that the whole subject matches, use `RegexAnchored` together with
  `RegexEndAnchored`. `^...$` is not enough: `$` also matches before a newline
  at the end of the subject, and with `RegexMultiline`, `^` and `$` match at
  the start and end of every line.
  """
  fun _bits(): U32 => 0x80000000 // PCRE2_ANCHORED

primitive RegexEndAnchored
  """
  A match must end at the end of the subject, not at the end of a line, even
  with `RegexMultiline`.

  A pattern compiled with this option always uses PCRE2's interpreter, even
  when `Regex.create` is called with `jit = true`. With this option, PCRE2's
  JIT can give results for a pattern that uses `(*ACCEPT)` that differ from
  the PCRE2 documentation and from the interpreter.
  """
  fun _bits(): U32 => 0x20000000 // PCRE2_ENDANCHORED

primitive _CompileOptions
  fun bits(options: ReadSeq[RegexCompileOption] box): U32 =>
    var result: U32 = 0
    for option in options.values() do
      result = result or option._bits()
    end
    result
