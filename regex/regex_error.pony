primitive RegexNoMatch
  """
  A search completed without error and found no match.
  """

primitive RegexDisposed
  """
  A `Regex` method or `MatchIterator` was used after calling `Regex.dispose()`.
  """

primitive RegexInvalidOffset
  """
  The start offset is past the end of the subject or inside a multi-byte UTF-8
  character.
  """

primitive RegexInvalidUtf8
  """
  The subject contains invalid UTF-8 bytes within the range PCRE2 validates.
  """

primitive RegexLimitExceeded
  """
  Matching or replacement exceeded a PCRE2 match, recursion depth, heap, or
  replacement limit. PCRE2's JIT does not enforce `(*LIMIT_DEPTH)` or
  `(*LIMIT_HEAP)`; those limits apply only in interpreter mode.
  """

primitive RegexEngineError
  """
  An internal, allocation, or pattern execution error occurred that does not
  belong to a more specific category.
  """

primitive RegexInvalidReplacement
  """
  The replacement string passed to `Regex.replace` contains invalid UTF-8,
  invalid `$` substitution syntax, or an invalid or unset capture reference.
  """

primitive RegexCaptureNotFound
  """
  No capture group in the pattern has the requested name.
  """

primitive RegexDuplicateCaptureName
  """
  More than one capture index in the pattern has the requested name, so
  `Regex.index` cannot return a single index.
  """

type RegexMatchError is
  ( RegexDisposed
  | RegexInvalidOffset
  | RegexInvalidUtf8
  | RegexLimitExceeded
  | RegexEngineError )
  """
  An error returned when matching fails.
  """

type RegexReplaceError is
  ( RegexMatchError
  | RegexInvalidReplacement )
  """
  An error returned when `Regex.replace` fails during matching or replacement
  expansion.
  """

type RegexIndexError is
  ( RegexDisposed
  | RegexCaptureNotFound
  | RegexDuplicateCaptureName )
  """
  An error returned when `Regex.index` cannot resolve a capture name.
  """

primitive _ClassifyMatchError
  fun apply(code: I32): RegexMatchError =>
    if (code <= _PCRE2.err_utf8_err1()) and
      (code >= _PCRE2.err_utf8_err21())
    then
      return RegexInvalidUtf8
    end

    match code
    | _PCRE2.err_badoffset() => RegexInvalidOffset
    | _PCRE2.err_badutfoffset() => RegexInvalidOffset
    | _PCRE2.err_jit_stacklimit() => RegexLimitExceeded
    | _PCRE2.err_matchlimit() => RegexLimitExceeded
    | _PCRE2.err_depthlimit() => RegexLimitExceeded
    | _PCRE2.err_heaplimit() => RegexLimitExceeded
    else
      RegexEngineError
    end

primitive _ClassifyReplaceError
  """
  Classifies non-positive error codes from `pcre2_substitute_8` called with
  `PCRE2_SUBSTITUTE_MATCHED` after subject UTF-8 validation succeeded, so any
  UTF-8 error code originates from the replacement string.
  """
  fun apply(code: I32): RegexReplaceError =>
    if (code <= _PCRE2.err_utf8_err1()) and
      (code >= _PCRE2.err_utf8_err21())
    then
      return RegexInvalidReplacement
    end

    match code
    | _PCRE2.err_badreplacement() => RegexInvalidReplacement
    | _PCRE2.err_nosubstring() => RegexInvalidReplacement
    | _PCRE2.err_nouniquesubstring() => RegexInvalidReplacement
    | _PCRE2.err_unavailable() => RegexInvalidReplacement
    | _PCRE2.err_unset() => RegexInvalidReplacement
    | _PCRE2.err_badrepescape() => RegexInvalidReplacement
    | _PCRE2.err_repmissingbrace() => RegexInvalidReplacement
    | _PCRE2.err_badsubstitution() => RegexInvalidReplacement
    | _PCRE2.err_replacecase() => RegexInvalidReplacement
    | _PCRE2.err_toomanyreplace() => RegexLimitExceeded
    | _PCRE2.err_toolargereplace() => RegexLimitExceeded
    else
      _ClassifyMatchError(code)
    end

primitive _ClassifyIndexError
  fun apply(code: I32): RegexIndexError =>
    match code
    | _PCRE2.err_nouniquesubstring() => RegexDuplicateCaptureName
    else
      RegexCaptureNotFound
    end
