primitive _MatchIteratorPending
primitive _MatchIteratorDone

type _MatchIteratorState is
  (_MatchIteratorPending | Match | RegexMatchError | _MatchIteratorDone)

class MatchIterator is Iterator[(Match | RegexMatchError)]
  """
  Iterates lazily over matches of a `Regex` against a subject, yielding each
  `Match` or a `RegexMatchError` if matching fails.

  Create a `MatchIterator` by calling `Regex.matches`. No search runs until
  `has_next()` or `next()` is called.

  Match each item with `match \exhaustive\` so errors are handled explicitly:

  ```pony
  for item in r.matches(subject) do
    match \exhaustive\ item
    | let m: Match =>
      // read captures from m
      m.dispose()
    | let _: RegexMatchError =>
      // handle match failure
      break
    end
  end
  ```

  Each yielded `Match` holds PCRE2 match data allocated outside the Pony heap.
  When you iterate over many matches, call `dispose()` on each `Match` after
  you read it so the match data is freed during the loop instead of staying
  allocated until garbage collection runs.

  If `Regex.dispose()` is called before `Regex.matches()` or while iteration
  is in progress, the next item yielded is `RegexDisposed` (unless `has_next()`
  has already recorded another `RegexMatchError`) and iteration ends. Once
  iteration has ended, later calls to `Regex.dispose()` do not make
  `has_next()` return `true`.
  """
  let _regex: Regex box
  let _subject: ByteSeq
  var _state: _MatchIteratorState = _MatchIteratorPending
  var _next_offset: USize
  var _next_options: U32 = 0
  var _attempt_offset: USize = 0
  var _first_attempt: Bool = true

  new _create(regex: Regex box, subject: ByteSeq, offset: USize = 0) =>
    _regex = regex
    _subject = subject
    _next_offset = offset

  fun ref has_next(): Bool =>
    """
    Returns true if another `Match` or `RegexMatchError` is available, or false
    once iteration has ended. Calling `has_next()` multiple times without
    calling `next()` returns the same result.

    Because `has_next()` returns true when a `RegexMatchError` is pending, do
    not use it alone to check whether a subject matches; use `Regex.has_match`
    instead.
    """
    _ensure_fetched()
    not (_state is _MatchIteratorDone)

  fun ref next(): (Match | RegexMatchError) ? =>
    """
    Returns the next `Match` or a `RegexMatchError`. After yielding a
    `RegexMatchError`, the iterator ends. Raises an error if iteration has
    already ended.
    """
    _ensure_fetched()
    match \exhaustive\ (_state = _MatchIteratorDone)
    | let m: Match =>
      (let more, let offset, let options) = _step(m)
      if more then
        _next_offset = offset
        _next_options = options
        _state = _MatchIteratorPending
      end
      m
    | let err: RegexMatchError =>
      err
    | _MatchIteratorDone =>
      error
    | _MatchIteratorPending =>
      _Unreachable()
      error
    end

  fun _attempt(): USize =>
    """
    Returns the start offset of the latest match attempt.
    """
    _attempt_offset

  fun _next_attempt(): USize =>
    _next_offset

  fun _is_pending(): Bool =>
    _state is _MatchIteratorPending

  fun _is_done(): Bool =>
    _state is _MatchIteratorDone

  fun _peek(): (Match box | RegexMatchError | None) =>
    match \exhaustive\ _state
    | let m: Match box => m
    | let err: RegexMatchError => err
    | _MatchIteratorPending => None
    | _MatchIteratorDone => None
    end

  fun ref _ensure_fetched() =>
    match \exhaustive\ _state
    | _MatchIteratorDone => None
    | let err: RegexMatchError => None
    | let m: Match =>
      if _regex._disposed() then
        m.dispose()
        _state = RegexDisposed
      end
    | _MatchIteratorPending =>
      if _regex._disposed() then
        _state = RegexDisposed
        return
      end
      let utf_opt = if _first_attempt then U32(0) else _PCRE2.no_utf_check() end
      _attempt_offset = _next_offset
      match \exhaustive\ _regex._match_or_error(
        _subject, _next_offset, _next_options or utf_opt)
      | let m: Match =>
        _first_attempt = false
        _state = m
      | RegexNoMatch =>
        _state = _MatchIteratorDone
      | let err: RegexMatchError =>
        _state = err
      end
    end

  fun _step(m: Match box): (Bool, USize, U32) =>
    """
    Computes where the attempt after `m` starts.
    """
    (let match_start, let match_end) = m._bounds()
    _NextMatchStep(_subject, _attempt_offset, match_start, match_end)
