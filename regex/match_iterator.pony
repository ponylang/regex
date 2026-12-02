class MatchIterator is Iterator[Match]
  """
  MatchIterator allows for calling code to repeatedly perform the same match
  against a subject string as an iterator. This lets callers repeat the match
  until no more matches exist.

  Each yielded `Match` holds PCRE2 match data allocated outside the Pony heap.
  When you iterate over many matches, call `dispose()` on each `Match` after
  you read it. `dispose()` frees the match data during the loop. Without
  calling `dispose()`, the match data stays allocated until garbage collection
  runs after the current behavior ends. `MatchIterator` prefetches one `Match`
  ahead, so use `Regex.apply` when you need only the first match.
  """
  let _regex: Regex box
  let _subject: String
  var _next: (Match | None) = None
  var _attempt_offset: USize = 0

  new create(regex': Regex box, subject': String, offset': USize = 0) =>
    """
    Creates a new Match Iterator from a regular expression and a subject
    string. The first search starts at `offset'`. See `Regex.matches` for the
    later searches.
    """
    _regex = regex'
    _subject = consume subject'
    _fetch(offset', 0)

  fun has_next(): Bool =>
    """
    Indicates whether there is another match available.
    """
    (_next isnt None) and (not _regex._disposed())

  fun ref next(): Match ? =>
    """
    Yields the next match to the regular expression or produces
    an error if there is no match.
    """
    if _regex._disposed() then
      match (_next = None)
      | let m: Match => m.dispose()
      end
      error
    end

    let m = (_next = None) as Match
    (let more, let offset, let options) = _step(m)
    if more then
      _fetch(offset, options or _PCRE2.no_utf_check())
    end
    m

  fun _attempt(): USize =>
    """
    Returns the start offset of the latest match attempt.
    """
    _attempt_offset

  fun _peek(): (Match box | None) =>
    """
    Returns the prefetched next match, if one is held.
    """
    _next

  fun ref _fetch(offset: USize, options: U32) =>
    _attempt_offset = offset
    _next =
      try
        Match._create(_subject, _regex._match(_subject, offset, options)?)
      else
        None
      end

  fun _step(m: Match box): (Bool, USize, U32) =>
    """
    Computes where the attempt after `m` starts, following
    `pcre2_next_match()` from PCRE2 10.47. Returns whether there is a next
    attempt, its offset and its options. One difference: when `\K` inside a
    lookaround makes the match end where its attempt started, this moves on
    by one character, where `pcre2_next_match()` moves over a whole `\r\n`
    under the CRLF, ANY and ANYCRLF newline conventions.
    """
    let attempt_start = _attempt_offset
    (let match_start, let match_end) = m._bounds()

    if (match_start != attempt_start) and (match_end == attempt_start) then
      // `\K` inside a lookaround can report a match that does not start at its
      // attempt but ends there. Move on by one character to make progress.
      ( attempt_start < _subject.size()
      , _NextCharBoundary(_subject, attempt_start)
      , 0 )
    elseif match_start == match_end then
      (match_end < _subject.size(), match_end, _PCRE2.not_empty_atstart())
    else
      (true, match_end, 0)
    end
