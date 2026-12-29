use "pony_test"

use @pcre2_config_8[I32](what: U32, where_to: Pointer[U32] tag)
use @pcre2_general_context_create_8[Pointer[U8]](
  private_malloc: @{(USize, _AllocCounter ref): Pointer[U8]},
  private_free: @{(Pointer[U8], _AllocCounter ref)},
  memory_data: _AllocCounter ref)
use @pcre2_general_context_free_8[None](gcontext: Pointer[U8] tag)
use @pcre2_match_data_create_8[Pointer[_Match]](
  ovecsize: U32,
  gcontext: Pointer[U8] tag)
use @malloc[Pointer[U8]](size: USize)
use @free[None](ptr: Pointer[U8])
use @pony_ctx[Pointer[None]]()
use @pony_triggergc[None](ctx: Pointer[None])

class \nodoc\ _AllocCounter
  var attempts: USize = 0
  var allocs: USize = 0
  var frees: USize = 0
  var fail: Bool = false
  var fail_at: (USize | None) = None

  fun ref reset() =>
    attempts = 0
    allocs = 0
    frees = 0
    fail = false
    fail_at = None

actor \nodoc\ Main is TestList
  new create(env: Env) => PonyTest(env, this)
  new make() => None

  fun tag tests(test: PonyTest) =>
    test(_TestApply)
    test(_TestGroups)
    test(_TestHasMatch)
    test(_TestMatchIterator)
    test(_TestMatchIteratorEmpty)
    test(_TestSplit)
    test(_TestError)
    test(_TestMatchesPositions)
    test(_TestMatchesOffset)
    test(_TestMatchesHasNext)
    test(_TestMatchesDisposeMatch)
    test(_TestMatchesDisposeRegex)
    test(_TestMatchesLookaroundKeep)
    test(_TestMatchesEmptyPattern)
    test(_TestMatchesInvariants)
    test(_TestMatchPositions)
    test(_TestMatchEndPosExclusive)
    test(_TestSplitBoundaries)
    test(_TestSplitLookaroundKeep)
    test(_TestSplitIteratorOracle)
    test(_TestNextCharBoundary)
    test(_TestCreateAllowLookaroundBsk)
    test(_TestCompileOptionBits)
    test(_TestCompileOptionBehavior)
    test(_TestCompileOptionAnchors)
    test(_TestCompileOptionAnchorOracle)
    test(_TestCompileOptionDocs)
    test(_TestCompileOptionValidity)
    test(_TestCompileOptionInvalidUtf8)
    test(_TestCompileOptionModeOracle)
    test(_TestCompileOptionSendable)
    test(_TestIndex)
    test(_TestSplitDispose)
    test(_TestSplitReuse)
    test(_TestSplitAllocations)
    test(_TestNeverBackslashC)
    test(_TestNoJitVerb)
    test(_TestInvalidUtf8AndOffset)
    test(_TestJitStackLimit)
    test(_TestGlobalReplaceConsistency)
    test(_TestRegexEscape)
    test.property(_TestRegexEscapeRoundTripProp)
    test.property(_TestRegexEscapeUtf8ValidityProp)
    test(_TestMatchDispose)
    test(_TestMatchKeepsRegexAlive)
    test(_TestErrorClassifiers)
    test(_TestMatchErrors)
    test(_TestReplaceAndEmptyBuffers)
    test.property(_TestCrossMethodErrorProp)
    test(_TestMatchIteratorLazyAndDisposal)
    test(_TestMatchFindNul)
    test(_TestMatchArrayU8)
    test(_TestOvectorBounds)
    test.property(_TestScanReplacementMatchesPCRE2Prop)
    test(_TestScanReplacementEdgeCases)
    test(_TestReplaceFastPaths)
    test(_TestReplaceMatchAtEndOfFullSubject)
    test.property(_TestReplacePathEquivalenceProp)
    ifdef windows and x86 then
      test(_TestWindowsJit)
    end

primitive \nodoc\ _JitAvailable
  fun apply(): Bool =>
    var v: U32 = 0
    @pcre2_config_8(U32(1), addressof v) // PCRE2_CONFIG_JIT
    v == 1

primitive \nodoc\ _CheckJit
  """
  A pattern compiled with RegexEndAnchored never uses JIT.
  """
  fun apply(h: (TestHelper | PropertyHelper), r: Regex box, jit: Bool) =>
    if _JitAvailable() then
      let end_anchored =
        (r._arg_options() and _OptionBits(RegexEndAnchored)) != 0
      let expected = jit and (not end_anchored)
      h.assert_eq[Bool](
        expected, r._jit_active(), "JIT state for jit=" + jit.string())
    else
      h.assert_false(r._jit_active(), "JIT active but PCRE2 reports no JIT")
    end

primitive \nodoc\ _OnBoundary
  fun apply(s: String box, i: USize): Bool =>
    if i == s.size() then return true end
    try (s(i)? and 0xC0) != 0x80 else false end

primitive \nodoc\ _ValidUtf8
  fun apply(s: String box): Bool =>
    var i: USize = 0
    try
      while i < s.size() do
        (let c, let len) = s.utf32(i.isize())?
        if (c == 0xFFFD) and (len == 1) then return false end
        i = i + len.usize()
      end
      true
    else
      false
    end

primitive \nodoc\ _ExpectBool
  fun apply(
    h: (TestHelper | PropertyHelper),
    res: (Bool | RegexMatchError),
    msg: String = "")
    : Bool ?
  =>
    match \exhaustive\ res
    | let b: Bool => b
    | let err: RegexMatchError =>
      h.fail("unexpected " + _ErrorTag(err) + ": " + msg)
      error
    end

primitive \nodoc\ _ExpectMatch
  fun apply(
    h: TestHelper,
    res: (Match | RegexNoMatch | RegexMatchError),
    msg: String = "")
    : Match ?
  =>
    match \exhaustive\ res
    | let m: Match => m
    | RegexNoMatch =>
      h.fail("unexpected RegexNoMatch: " + msg)
      error
    | let err: RegexMatchError =>
      h.fail("unexpected " + _ErrorTag(err) + ": " + msg)
      error
    end

primitive \nodoc\ _ExpectIterMatch
  fun apply(h: TestHelper, res: (Match | RegexMatchError), msg: String = "")
    : Match ?
  =>
    match \exhaustive\ res
    | let m: Match => m
    | let err: RegexMatchError =>
      h.fail("unexpected iterator " + _ErrorTag(err) + ": " + msg)
      error
    end

primitive \nodoc\ _ExpectSplit
  fun apply(
    h: TestHelper,
    res: (Array[String] iso | RegexMatchError),
    msg: String = "")
    : Array[String] iso^ ?
  =>
    match \exhaustive\ consume res
    | let a: Array[String] iso => consume a
    | let err: RegexMatchError =>
      h.fail("unexpected split " + _ErrorTag(err) + ": " + msg)
      error
    end

primitive \nodoc\ _ExpectReplace
  fun apply(
    h: TestHelper,
    res: (String iso | RegexNoMatch | RegexReplaceError),
    msg: String = "")
    : String iso^ ?
  =>
    match \exhaustive\ consume res
    | let s: String iso => consume s
    | RegexNoMatch =>
      h.fail("unexpected replace RegexNoMatch: " + msg)
      error
    | let err: RegexReplaceError =>
      h.fail("unexpected replace " + _ErrorTag(err) + ": " + msg)
      error
    end

primitive \nodoc\ _ExpectReplaceBytes
  fun apply(
    h: TestHelper,
    res: (Array[U8] iso | RegexNoMatch | RegexReplaceError),
    msg: String = "")
    : Array[U8] iso^ ?
  =>
    match \exhaustive\ consume res
    | let a: Array[U8] iso => consume a
    | RegexNoMatch =>
      h.fail("unexpected replace RegexNoMatch: " + msg)
      error
    | let err: RegexReplaceError =>
      h.fail("unexpected replace " + _ErrorTag(err) + ": " + msg)
      error
    end

primitive \nodoc\ _ExpectIndex
  fun apply(
    h: TestHelper,
    res: (USize | RegexIndexError),
    msg: String = "")
    : USize ?
  =>
    match \exhaustive\ res
    | let i: USize => i
    | let err: RegexIndexError =>
      let tag' =
        match \exhaustive\ err
        | RegexDisposed => "disposed"
        | RegexCaptureNotFound => "capture-not-found"
        | RegexDuplicateCaptureName => "duplicate-capture-name"
        end
      h.fail("unexpected " + tag' + ": " + msg)
      error
    end

primitive \nodoc\ _AssertIterErr
  fun apply(
    h: TestHelper,
    it: MatchIterator,
    expected: RegexMatchError,
    msg: String)
    ?
  =>
    h.assert_true(it.has_next(), msg + " has_next")
    h.assert_true(it.next()? is expected, msg + " err")
    h.assert_false(it.has_next(), msg + " done")

primitive \nodoc\ _CheckAttempt
  """
  Fails the test unless the iterator's latest attempt and any pending next
  attempt start at or before the end of the subject, on a character boundary.
  """
  fun apply(
    h: TestHelper,
    it: MatchIterator box,
    subject: String box,
    what: String)
    ?
  =>
    let a = it._attempt()
    if not ((a <= subject.size()) and _OnBoundary(subject, a)) then
      h.fail(what + ": attempt at bad offset " + a.string())
      error
    end
    if it._is_pending() then
      let n = it._next_attempt()
      if not ((n <= subject.size()) and _OnBoundary(subject, n)) then
        h.fail(what + ": next attempt at bad offset " + n.string())
        error
      end
    end

primitive \nodoc\ _Iterate
  """
  Drains `it` and returns each match as "start,end". Fails the test when
  has_next and next disagree, when an error is yielded, when the count exceeds
  2 * size + 2 (at most two matches start at each offset), when the next
  attempt starts past the end of the subject or inside a character, or when
  `end_pos_exclusive()` differs from the start plus the size of the matched
  text.
  """
  fun apply(
    h: TestHelper,
    it: MatchIterator,
    subject: String box,
    what: String)
    : Array[String] ?
  =>
    let out = Array[String]
    let cap = (2 * subject.size()) + 2
    while it.has_next() do
      if out.size() == cap then
        h.fail(what + ": more than " + cap.string() + " matches")
        error
      end
      let item =
        try
          it.next()?
        else
          h.fail(what + ": has_next was true but next errored")
          error
        end
      let m = _ExpectIterMatch(h, item, what)?
      _CheckAttempt(h, it, subject, what)?
      let s = m.start_pos()
      let e = s + m(0)?.size()
      let finish = m.end_pos_exclusive()
      if finish != e then
        h.fail(what + ": end_pos_exclusive " + finish.string() + " at " +
          s.string() + ", expected " + e.string())
        error
      end
      out.push(s.string() + "," + e.string())
      m.dispose()
    end
    let extra = try it.next()?; true else false end
    if extra then
      h.fail(what + ": next returned a match after has_next was false")
      error
    end
    out

primitive \nodoc\ _AssertMatches
  fun apply(
    h: TestHelper,
    pattern: String,
    subject: String,
    expect: Array[String] val,
    offset: USize = 0)
    ?
  =>
    for jit in [true; false].values() do
      let what: String = pattern + " / " + subject + " jit=" + jit.string()
      let r = Regex(pattern, jit)?
      _CheckJit(h, r, jit)
      let got = _Iterate(h, r.matches(subject, offset), subject, what)?
      h.assert_array_eq[String](expect, got, what)
    end

primitive \nodoc\ _Subjects
  """
  Every string of zero to `max` items from `alphabet`, the empty string
  first.
  """
  fun apply(alphabet: Array[String] val, max: USize): Array[String] val =>
    recover val
      let out = Array[String]
      out.push("")
      var level = Array[String]
      level.push("")
      var n: USize = 0
      while n < max do
        let next' = Array[String]
        for p in level.values() do
          for a in alphabet.values() do
            let s: String = p + a
            next'.push(s)
            out.push(s)
          end
        end
        level = next'
        n = n + 1
      end
      out
    end

class \nodoc\ iso _TestMatchesPositions is UnitTest
  """
  Exact match positions for empty matches, `\r\n` under CRLF, multi-byte
  characters and `\K`.
  """
  fun name(): String => "regex/Regex.matches/positions"

  fun apply(h: TestHelper) ? =>
    _AssertMatches(h, "(*LF)(?m)^$", "a\n\nb", ["2,2"])?
    _AssertMatches(h, "a*", "aaa", ["0,3"; "3,3"])?
    _AssertMatches(h, "x?", "ab", ["0,0"; "1,1"; "2,2"])?
    _AssertMatches(h, "\\Gx*|b", "ab", ["0,0"; "1,2"; "2,2"])?
    _AssertMatches(
      h,
      "(*CRLF)x*|\\n",
      "a\r\nb",
      ["0,0"; "1,1"; "2,2"; "2,3"; "3,3"; "4,4"])?
    _AssertMatches(h, "", "éa", ["0,0"; "2,2"; "3,3"])?
    _AssertMatches(h, "", "", ["0,0"])?
    _AssertMatches(h, "a", "", Array[String])?
    _AssertMatches(h, "\\d+", "a1b22c333", ["1,2"; "3,5"; "6,9"])?
    _AssertMatches(h, "é\\K.", "ébééx", ["2,3"; "5,7"])?
    _AssertMatches(h, "a\\Ka", "aaa", ["1,2"])?
    _AssertMatches(h, "a\\Kb", "abab", ["1,2"; "3,4"])?

class \nodoc\ iso _TestMatchesOffset is UnitTest
  fun name(): String => "regex/Regex.matches/offset"

  fun apply(h: TestHelper) ? =>
    _AssertMatches(h, "\\d+", "a1b22c333", ["4,5"; "6,9"], 4)?
    _AssertMatches(h, "", "éa", ["2,2"; "3,3"], 2)?
    _AssertMatches(h, "", "éa", ["3,3"], 3)?

class \nodoc\ iso _TestMatchesHasNext is UnitTest
  fun name(): String => "regex/Regex.matches/has_next"

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let j: String = "jit=" + jit.string()
      let r = Regex("x?", jit)?
      _CheckJit(h, r, jit)
      let it = r.matches("ab")
      for expect in [as USize: 0; 1; 2].values() do
        h.assert_true(it.has_next(), j)
        let m = _ExpectIterMatch(h, it.next()?, j)?
        h.assert_eq[USize](expect, m.start_pos(), j)
        m.dispose()
      end
      h.assert_false(it.has_next(), j)
      h.assert_false(try it.next()?; true else false end, j)
      h.assert_false(try it.next()?; true else false end, j)
      h.assert_false(it.has_next(), j)

      let r0 = Regex("a", jit)?
      _CheckJit(h, r0, jit)
      let none = r0.matches("")
      h.assert_false(none.has_next(), j)
      h.assert_false(try none.next()?; true else false end, j)

      // A caller that never calls has_next stops on next's error.
      let r2 = Regex("(*CRLF)x*|\\n", jit)?
      _CheckJit(h, r2, jit)
      let it2 = r2.matches("a\r\nb")
      let got = Array[String]
      while true do
        if got.size() > 10 then
          h.fail("next-only loop did not stop")
          error
        end
        let item = try it2.next()? else break end
        let m = _ExpectIterMatch(h, item, j)?
        got.push(m.start_pos().string() + "," +
          (m.start_pos() + m(0)?.size()).string())
        m.dispose()
      end
      h.assert_array_eq[String](
        ["0,0"; "1,1"; "2,2"; "2,3"; "3,3"; "4,4"], got, j)
    end

class \nodoc\ iso _TestMatchesDisposeMatch is UnitTest
  fun name(): String => "regex/Regex.matches/dispose-match"

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let j: String = "jit=" + jit.string()
      let r = Regex("(*CRLF)x*|\\n", jit)?
      _CheckJit(h, r, jit)
      let it = r.matches("a\r\nb")
      let got = Array[String]
      while it.has_next() do
        if got.size() > 10 then
          h.fail("did not stop")
          error
        end
        let m = _ExpectIterMatch(h, it.next()?, j)?
        h.assert_false(m._disposed(), "before dispose " + j)
        got.push(m.start_pos().string() + "," +
          (m.start_pos() + m(0)?.size()).string())
        m.dispose()
        h.assert_true(m._disposed(), "after dispose " + j)
        m.dispose()
        h.assert_true(m._disposed(), "after second dispose " + j)
      end
      h.assert_array_eq[String](
        ["0,0"; "1,1"; "2,2"; "2,3"; "3,3"; "4,4"], got, j)

      let single = _ExpectMatch(h, r("a\r\nb"), j)?
      h.assert_false(single._disposed(), "apply before dispose " + j)
      single.dispose()
      h.assert_true(single._disposed(), "apply after dispose " + j)
      single.dispose()
      h.assert_true(single._disposed(), "apply second dispose " + j)
    end

class \nodoc\ iso _TestMatchesDisposeRegex is UnitTest
  fun name(): String => "regex/Regex.matches/dispose-regex"

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let j: String = "jit=" + jit.string()
      let r1 = Regex("a", jit)?
      _CheckJit(h, r1, jit)
      let it1 = r1.matches("aaa")
      h.assert_true(it1.has_next(), "it1 fetch " + j)
      let p1 = it1._peek() as Match box
      h.assert_false(p1._disposed(), "p1 before dispose " + j)
      r1.dispose()
      h.assert_true(it1.has_next(), "it1 has_next yields disposed " + j)
      h.assert_true(p1._disposed(), "p1 freed on has_next " + j)
      h.assert_true(
        it1.next()? is RegexDisposed, "it1 yields RegexDisposed " + j)
      h.assert_false(it1.has_next(), "it1 done after RegexDisposed " + j)
      h.assert_true(it1._peek() is None, "it1 peek after next " + j)

      let r2 = Regex("a", jit)?
      _CheckJit(h, r2, jit)
      let it2 = r2.matches("aaa")
      let first = _ExpectIterMatch(h, it2.next()?, j)?
      h.assert_eq[USize](0, first.start_pos(), j)
      first.dispose()
      h.assert_true(it2.has_next(), j)
      let p2 = it2._peek() as Match box
      h.assert_false(p2._disposed(), "p2 before dispose " + j)
      r2.dispose()
      h.assert_true(it2.has_next(), "it2 has_next yields disposed " + j)
      h.assert_true(p2._disposed(), "p2 freed on has_next " + j)
      h.assert_true(
        it2.next()? is RegexDisposed, "it2 yields RegexDisposed " + j)
      h.assert_false(it2.has_next(), "it2 done after RegexDisposed " + j)
      h.assert_true(it2._peek() is None, "it2 peek after next " + j)
      h.assert_false(try it2.next()?; true else false end, j)

      let r3 = Regex("a", jit)?
      _CheckJit(h, r3, jit)
      r3.dispose()
      let it3 = r3.matches("aaa")
      h.assert_true(it3.has_next(), "it3 has_next " + j)
      h.assert_true(
        it3.next()? is RegexDisposed, "it3 yields RegexDisposed " + j)
      h.assert_false(it3.has_next(), "it3 done " + j)
      h.assert_false(try it3.next()?; true else false end, j)
    end

primitive \nodoc\ _LookaroundInvariants
  """
  Results for `\K` inside a lookaround are undefined. Check only what every
  correct iterator gives: it ends, offsets are on character boundaries and
  inside the subject, the text is valid UTF-8, and JIT and interpreter agree.
  """
  fun apply(h: TestHelper, pattern: String, subject: String) ? =>
    var first: (Array[String] val | None) = None
    for jit in [true; false].values() do
      let what: String = pattern + " / " + subject + " jit=" + jit.string()
      let r = Regex._create_allow_lookaround_bsk(pattern, jit)?
      _CheckJit(h, r, jit)
      let it = r.matches(subject)
      let cap = (2 * subject.size()) + 2
      let seq = recover iso Array[String] end
      while it.has_next() do
        if seq.size() == cap then
          h.fail(what + ": more than " + cap.string() + " matches")
          error
        end
        let m = _ExpectIterMatch(h, it.next()?, what)?
        _CheckAttempt(h, it, subject, what)?
        let start = m.start_pos()
        if not ((start <= subject.size()) and _OnBoundary(subject, start)) then
          h.fail(what + ": bad start " + start.string())
          error
        end
        let finish = m.end_pos_exclusive()
        let finish_ok = _OnBoundary(subject, finish)
        if not ((finish <= subject.size()) and finish_ok) then
          h.fail(what + ": bad end " + finish.string())
          error
        end
        let text: String = m(0)?
        h.assert_true(_ValidUtf8(text), what + ": invalid UTF-8 text")
        seq.push(start.string() + ":" + text)
        m.dispose()
      end
      let s: Array[String] val = consume seq
      match first
      | let f: Array[String] val =>
        if _JitAvailable() then
          h.assert_array_eq[String](f, s, what + ": JIT and interpreter differ")
        end
      else
        first = s
      end
    end

class \nodoc\ iso _TestMatchesLookaroundKeep is UnitTest
  fun name(): String => "regex/Regex.matches/lookaround-keep"

  fun apply(h: TestHelper) ? =>
    _LookaroundInvariants(h, "(?=ab\\K)", "abab")?
    _LookaroundInvariants(h, "(?<=\\Ka)", "abab")?
    _LookaroundInvariants(h, "(?<=\\Ka)", "aba")?
    _LookaroundInvariants(h, "(?<=\\Ka)|", "a")?
    _LookaroundInvariants(h, "|(?<=\\Ka)", "aa")?
    _LookaroundInvariants(h, "(?<=\\Ké)", "aéé")?
    _LookaroundInvariants(h, "(?<=\\Ké)", "éééé")?
    _LookaroundInvariants(h, "(?=éé\\K)", "éééé")?
    _LookaroundInvariants(h, "(?<=\\K.)", "éé")?
    _LookaroundInvariants(h, "(*CRLF)(?=\\r\\K)|\\n", "a\r\nb")?

class \nodoc\ iso _TestMatchesEmptyPattern is UnitTest
  """
  The empty pattern matches once at every character boundary, for 1- to
  4-byte characters.
  """
  fun name(): String => "regex/Regex.matches/empty-pattern"

  fun apply(h: TestHelper) ? =>
    let subjects = _Subjects(["a"; "é"; "€"; "𝄞"; "\n"], 3)
    for jit in [true; false].values() do
      let r = Regex("", jit)?
      _CheckJit(h, r, jit)
      for s in subjects.values() do
        let expect = Array[String]
        var i: USize = 0
        while i < s.size() do
          expect.push(i.string() + "," + i.string())
          i = i + s.utf32(i.isize())?._2.usize()
        end
        expect.push(s.size().string() + "," + s.size().string())
        let what: String = "\"\" / " + s + " jit=" + jit.string()
        h.assert_array_eq[String](
          expect, _Iterate(h, r.matches(s), s, what)?, what)
      end
    end

class \nodoc\ iso _TestMatchesInvariants is UnitTest
  """
  For patterns without `\K` in a lookaround: matches are in order, do not
  overlap, never repeat an empty match at one offset, lie on character
  boundaries, and report the text at their offsets. JIT and interpreter
  agree.
  """
  fun name(): String => "regex/Regex.matches/invariants"

  fun apply(h: TestHelper) ? =>
    let patterns =
      [ "x?"; "a*"; ""; "(?m)^"; "(?m)$"; "\\b"; "\\B"
        "a?|b"; "\\Gx*|b"; "(*CRLF)x*|\\n"; "(*ANYCRLF)(?m)$"; "(?m)^$"; "é?"
        "(?=a)"; "(?<=a)"; "a\\K"; "\\K"; ".\\K"; "b+"; "a\\Kb"; "a\\Ka"; "$"
        "\\z"; "(*CRLF)(?m)^"; "\\R?" ]
    let subjects = _Subjects(["a"; "b"; "\n"; "\r"; "é"; "😀"], 3)
    for p in patterns.values() do
      let rj = Regex(p, true)?
      let ri = Regex(p, false)?
      _CheckJit(h, rj, true)
      _CheckJit(h, ri, false)
      for s in subjects.values() do
        var first: (Array[String] | None) = None
        for r in [rj; ri].values() do
          let what: String = p + " / " + s + " jit=" + r._jit_active().string()
          let seq = _Iterate(h, r.matches(s), s, what)?
          var prev_end: USize = 0
          var prev_empty_at: (USize | None) = None
          var last_empty = false
          let it = r.matches(s)
          var count: USize = 0
          while it.has_next() do
            count = count + 1
            if count > ((2 * s.size()) + 2) then
              h.fail(what + ": too many matches")
              error
            end
            let m = _ExpectIterMatch(h, it.next()?, what)?
            let start = m.start_pos()
            let text: String = m(0)?
            let match_end = start + text.size()
            let on_boundaries =
              _OnBoundary(s, start) and _OnBoundary(s, match_end)
            if not ((match_end <= s.size()) and on_boundaries) then
              h.fail(what + ": bad offsets " + start.string())
              error
            end
            if s.substring(start.isize(), match_end.isize()) != text then
              h.fail(what + ": text differs at " + start.string())
              error
            end
            if start < prev_end then
              h.fail(what + ": overlap at " + start.string())
              error
            end
            if (text.size() == 0) then
              match prev_empty_at
              | let pe: USize =>
                if pe == start then
                  h.fail(what + ": repeated empty match at " + start.string())
                  error
                end
              end
              prev_empty_at = start
            else
              prev_empty_at = None
            end
            prev_end = match_end
            last_empty = text.size() == 0
            m.dispose()
          end
          // Nothing matches from where the iteration stopped. After an empty
          // last match, only another empty match may be there.
          let options =
            if last_empty then _PCRE2.not_empty_atstart() else U32(0) end
          match \exhaustive\ r._match_or_error(s, prev_end, options)
          | let rem: Match =>
            rem.dispose()
            h.fail(what + ": a match remains from " + prev_end.string())
            error
          | RegexNoMatch => None
          | let _: RegexMatchError =>
            h.fail(what + ": unexpected error after iteration")
            error
          end
          match first
          | let f: Array[String] =>
            if _JitAvailable() then
              h.assert_array_eq[String](f, seq, what + ": JIT differs")
            end
          else
            first = seq
          end
        end
      end
    end

class \nodoc\ iso _TestMatchEndPosExclusive is UnitTest
  """
  end_pos_exclusive is where the match ends. When `\K` inside a lookahead
  makes a match end before it starts, end_pos_exclusive is less than
  start_pos.
  """
  fun name(): String => "regex/Match.end_pos_exclusive"

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let j: String = "jit=" + jit.string()
      let r1 = Regex("b+", jit)?
      _CheckJit(h, r1, jit)
      let m1 = _ExpectMatch(h, r1("abbc"), j)?
      h.assert_eq[USize](1, m1.start_pos(), j)
      h.assert_eq[USize](3, m1.end_pos_exclusive(), j)
      m1.dispose()

      let r2 = Regex("x?", jit)?
      _CheckJit(h, r2, jit)
      h.assert_eq[USize](
        0, _ExpectMatch(h, r2("ab"), j)?.end_pos_exclusive(), j)
      h.assert_eq[USize](
        1, _ExpectMatch(h, r2("ab", 1), j)?.end_pos_exclusive(), j)
      h.assert_eq[USize](
        2, _ExpectMatch(h, r2("ab", 2), j)?.end_pos_exclusive(), j)

      let r3 = Regex("a\\Kb", jit)?
      _CheckJit(h, r3, jit)
      let m3 = _ExpectMatch(h, r3("xab"), j)?
      h.assert_eq[USize](2, m3.start_pos(), j)
      h.assert_eq[USize](3, m3.end_pos_exclusive(), j)
      m3.dispose()

      let r4 = Regex("é", jit)?
      _CheckJit(h, r4, jit)
      let m4 = _ExpectMatch(h, r4("aéb"), j)?
      h.assert_eq[USize](1, m4.start_pos(), j)
      h.assert_eq[USize](3, m4.end_pos_exclusive(), j)
      h.assert_eq[USize](2, m4.end_pos(), j)
      m4.dispose()

      // With `\K` inside a lookahead, PCRE2 reports a match that ends before
      // it starts. Only that order is part of the end_pos_exclusive contract,
      // so only the order is checked.
      let r5 = Regex._create_allow_lookaround_bsk("(?=ab\\K)", jit)?
      _CheckJit(h, r5, jit)
      let m5 = _ExpectMatch(h, r5("abab"), j)?
      h.assert_true(m5.end_pos_exclusive() < m5.start_pos(), j)
      m5.dispose()
    end

class \nodoc\ iso _TestMatchPositions is UnitTest
  """
  For a match from `Regex.apply`, start_pos is the start of the reported
  match, and end_pos follows from it.
  """
  fun name(): String => "regex/Match/positions"

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let j: String = "jit=" + jit.string()
      let r1 = Regex("a\\Kb", jit)?
      _CheckJit(h, r1, jit)
      let m1 = _ExpectMatch(h, r1("xab"), j)?
      h.assert_eq[USize](2, m1.start_pos(), j)
      h.assert_eq[String]("b", m1(0)?, j)
      h.assert_eq[USize](2, m1.end_pos(), j)
      m1.dispose()

      let r2 = Regex("a\\Ka", jit)?
      _CheckJit(h, r2, jit)
      let m2 = _ExpectMatch(h, r2("aaa"), j)?
      h.assert_eq[USize](1, m2.start_pos(), j)
      h.assert_eq[USize](1, m2.end_pos(), j)
      m2.dispose()

      // An empty match: end_pos is start_pos - 1, wrapping at offset 0.
      let r3 = Regex("x?", jit)?
      _CheckJit(h, r3, jit)
      h.assert_eq[USize](
        USize.max_value(), _ExpectMatch(h, r3("ab"), j)?.end_pos(), j)
      h.assert_eq[USize](0, _ExpectMatch(h, r3("ab", 1), j)?.end_pos(), j)
    end

class \nodoc\ iso _TestSplitBoundaries is UnitTest
  fun name(): String => "regex/Regex.split/boundaries"

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let j: String = "jit=" + jit.string()
      let k = Regex("a\\Kb", jit)?
      _CheckJit(h, k, jit)
      h.assert_array_eq[String](
        ["xa"; "y"], _ExpectSplit(h, k.split("xaby"), j)?, j)
      h.assert_array_eq[String](["aa"], _ExpectSplit(h, k.split("aab"), j)?, j)
      h.assert_array_eq[String](
        ["a"; "a"], _ExpectSplit(h, k.split("abab"), j)?, j)
      let ek = Regex("a\\K", jit)?
      _CheckJit(h, ek, jit)
      h.assert_array_eq[String](
        ["xay"], _ExpectSplit(h, ek.split("xay"), j)?, j)
      let la = Regex("(?=y)", jit)?
      _CheckJit(h, la, jit)
      h.assert_array_eq[String](
        ["xay"], _ExpectSplit(h, la.split("xay"), j)?, j)
      let c = Regex(",", jit)?
      _CheckJit(h, c, jit)
      h.assert_array_eq[String](
        Array[String], _ExpectSplit(h, c.split("a,b", 3), j)?, j)
      h.assert_true(c.split("a,b", 5) is RegexInvalidOffset, "past end " + j)
      h.assert_array_eq[String](
        ["a"; "b"; ""; "c"], _ExpectSplit(h, c.split("a,b,,c"), j)?, j)
      h.assert_array_eq[String](
        ["a"; "b"], _ExpectSplit(h, c.split("a,b,"), j)?, j)
      h.assert_array_eq[String](
        ["a"; "b"; ""], _ExpectSplit(h, c.split("a,b,,"), j)?, j)
      h.assert_array_eq[String]([""], _ExpectSplit(h, c.split(","), j)?, j)
      h.assert_array_eq[String](
        Array[String], _ExpectSplit(h, c.split(""), j)?, j)
      h.assert_array_eq[String](
        ["b"; "c"], _ExpectSplit(h, c.split("a,b,c", 2), j)?, j)
    end

class \nodoc\ iso _TestSplitLookaroundKeep is UnitTest
  """
  Results are undefined for `\K` inside a lookaround. Check that split ends,
  every piece is valid UTF-8, and JIT and interpreter agree.
  """
  fun name(): String => "regex/Regex.split/lookaround-keep"

  fun apply(h: TestHelper) ? =>
    let rows =
      [ ("(?=ab\\K)", "abab"); ("(?<=\\Ka)", "abab")
        ("(?<=\\Ka)b", "abab"); ("(?<=\\Ka)", "aéa"); ("(?<=\\Ké)", "éééé")
        ("(?=éé\\K)", "éééé") ]
    for (p, s) in rows.values() do
      var first: (Array[String] val | None) = None
      for jit in [true; false].values() do
        let what: String = p + " / " + s + " jit=" + jit.string()
        let r = Regex._create_allow_lookaround_bsk(p, jit)?
        _CheckJit(h, r, jit)
        let pieces: Array[String] val = _ExpectSplit(h, r.split(s), what)?
        for piece in pieces.values() do
          h.assert_true(_ValidUtf8(piece), what + ": invalid UTF-8 piece")
        end
        match first
        | let f: Array[String] val =>
          if _JitAvailable() then
            h.assert_array_eq[String](f, pieces, what + ": JIT differs")
          end
        else
          first = pieces
        end
      end
    end

class \nodoc\ iso _TestSplitIteratorOracle is UnitTest
  """
  split cuts where the iterator's non-empty matches start and resumes where
  they end.
  """
  fun name(): String => "regex/Regex.split/iterator-oracle"

  fun apply(h: TestHelper) ? =>
    let patterns =
      [ "a*"; "x?"; ","; "a\\Kb"; "a\\K"; "é\\K."; "(?=a)"
        "b|ab"; "x*|ab"; "a\\Ka"; "\\R"; "(*CRLF)x*|\\n"; "."; "a+?"
        "(?<=a)b*" ]
    let subjects = _Subjects(["a"; "b"; ","; "\r"; "\n"; "é"], 3)
    for p in patterns.values() do
      for jit in [true; false].values() do
        let r = Regex(p, jit)?
        _CheckJit(h, r, jit)
        for s in subjects.values() do
          let what: String = p + " / " + s + " jit=" + jit.string()
          let expect = Array[String]
          var off: USize = 0
          let it = r.matches(s)
          var count: USize = 0
          while it.has_next() do
            count = count + 1
            if count > ((2 * s.size()) + 2) then
              h.fail(what + ": too many matches")
              error
            end
            let m = _ExpectIterMatch(h, it.next()?, what)?
            let text: String = m(0)?
            if text.size() > 0 then
              expect.push(s.substring(off.isize(), m.start_pos().isize()))
              off = m.start_pos() + text.size()
            end
            m.dispose()
          end
          if off < s.size() then
            expect.push(s.substring(off.isize()))
          end
          h.assert_array_eq[String](
            expect, _ExpectSplit(h, r.split(s), what)?, what)
        end
      end
    end

class \nodoc\ iso _TestNextCharBoundary is UnitTest
  fun name(): String => "regex/_NextCharBoundary"

  fun apply(h: TestHelper) ? =>
    h.assert_eq[USize](1, _NextCharBoundary("abc", 0))
    h.assert_eq[USize](3, _NextCharBoundary("abc", 2))
    h.assert_eq[USize](4, _NextCharBoundary("abc", 3))
    h.assert_eq[USize](1, _NextCharBoundary("", 0))
    h.assert_eq[USize](2, _NextCharBoundary("é", 1))
    for s in _Subjects(["a"; "é"; "中"; "😀"], 3).values() do
      var o: USize = 0
      while o < s.size() do
        let len = s.utf32(o.isize())?._2.usize()
        h.assert_eq[USize](o + len, _NextCharBoundary(s, o), s)
        o = o + len
      end
      h.assert_eq[USize](s.size() + 1, _NextCharBoundary(s, s.size()), s)
    end

class \nodoc\ iso _TestCreateAllowLookaroundBsk is UnitTest
  fun name(): String => "regex/Regex._create_allow_lookaround_bsk"

  fun apply(h: TestHelper) =>
    for jit in [true; false].values() do
      try
        _CheckJit(h, Regex._create_allow_lookaround_bsk("(?=ab\\K)", jit)?, jit)
      else
        h.fail("(?=ab\\K) did not compile")
      end
      h.assert_error({() ? => Regex._create_allow_lookaround_bsk("(", jit)? })
    end
    let plain = try Regex("(?=ab\\K)")?; true else false end
    h.log("plain compile of (?=ab\\K) succeeded: " + plain.string())

class \nodoc\ iso _TestApply is UnitTest
  """
  Tests basic compilation and matching.
  """
  fun name(): String => "regex/Regex.apply"

  fun apply(h: TestHelper) ? =>
    let r = Regex("\\d+")?
    let m = _ExpectMatch(h, r("ab1234"))?
    h.assert_eq[String](m(0)?, "1234")
    h.assert_eq[USize](USize(2), m.start_pos())
    h.assert_eq[USize](USize(5), m.end_pos())
    m.dispose()

class \nodoc\ iso _TestGroups is UnitTest
  """
  Tests basic compilation and matching.
  """
  fun name(): String => "regex/Regex.groups"

  fun apply(h: TestHelper) ? =>
    let r = Regex("""(\d+)?\.(\d+)?""")?
    let m1 = _ExpectMatch(h, r("123.456"))?
    h.assert_eq[String](m1(0)?, "123.456")
    h.assert_eq[String](m1(1)?, "123")
    h.assert_eq[String](m1(2)?, "456")
    h.assert_array_eq[String](m1.groups(), ["123"; "456"])
    m1.dispose()

    let m2 = _ExpectMatch(h, r("123."))?
    h.assert_eq[String](m2(0)?, "123.")
    h.assert_eq[String](m2(1)?, "123")
    h.assert_error({() ? => m2(2)? })
    h.assert_array_eq[String](m2.groups(), ["123"; ""])
    m2.dispose()

    let m3 = _ExpectMatch(h, r(".456"))?
    h.assert_eq[String](m3(0)?, ".456")
    h.assert_error({() ? => m3(1)? })
    h.assert_eq[String](m3(2)?, "456")
    h.assert_array_eq[String](m3.groups(), [""; "456"])
    m3.dispose()

class \nodoc\ iso _TestHasMatch is UnitTest
  fun name(): String => "regex/Regex.has_match"

  fun apply(h: TestHelper) ? =>
    let r = Regex("\\d+")?
    h.assert_true(_ExpectBool(h, r.has_match("1234"))?, "has_match 1234")
    h.assert_false(_ExpectBool(h, r.has_match("asdf"))?, "has_match asdf")

class \nodoc\ iso _TestMatchIterator is UnitTest
  """
  Tests the match iterator
  """
  fun name(): String => "regex/Regex.matches"

  fun apply(h: TestHelper) ? =>
    let r = Regex("([+-]?\\s*\\d+[dD]\\d+|[+-]?\\s*\\d+)")?
    let matches = r.matches("9d6+4d20+30-5d5+12-60")

    let m1 = _ExpectIterMatch(h, matches.next()?)?
    h.assert_eq[String](m1(0)?, "9d6")
    m1.dispose()
    let m2 = _ExpectIterMatch(h, matches.next()?)?
    h.assert_eq[String](m2(0)?, "+4d20")
    m2.dispose()
    let m3 = _ExpectIterMatch(h, matches.next()?)?
    h.assert_eq[String](m3(0)?, "+30")
    m3.dispose()
    let m4 = _ExpectIterMatch(h, matches.next()?)?
    h.assert_eq[String](m4(0)?, "-5d5")
    m4.dispose()
    let m5 = _ExpectIterMatch(h, matches.next()?)?
    h.assert_eq[String](m5(0)?, "+12")
    m5.dispose()
    let m6 = _ExpectIterMatch(h, matches.next()?)?
    h.assert_eq[String](m6(0)?, "-60")
    m6.dispose()
    h.assert_false(matches.has_next())

class \nodoc\ iso _TestMatchIteratorEmpty is UnitTest
  """
  Tests the match iterator when the subject doesn't contain any matches
  for the regular expression
  """
  fun name(): String => "regex/Regex.matches/nomatch"

  fun apply(h: TestHelper) ? =>
    let r = Regex("([+-]?\\s*\\d+[dD]\\d+|[+-]?\\s*\\d+)")?
    let matches = r.matches("nevergonnaletyoudown")

    h.assert_false(matches.has_next())

class \nodoc\ iso _TestSplit is UnitTest
  """
  Tests split.
  """
  fun name(): String => "regex/Regex.split"

  fun apply(h: TestHelper) ? =>
    h.assert_array_eq[String](
      ["ab"; "cd"; "ef"],
      _ExpectSplit(h, Regex("\\d+")?.split("ab12cd34ef"))?)
    h.assert_array_eq[String](
      ["abcdef"], _ExpectSplit(h, Regex("\\d*")?.split("abcdef"))?)
    h.assert_array_eq[String](
      ["abc"; "def"], _ExpectSplit(h, Regex("\\d*")?.split("abc1def"))?)

class \nodoc\ iso _TestError is UnitTest
  """
  Tests basic compilation failure.
  """
  fun name(): String => "regex/Regex.create/fails"

  fun apply(h: TestHelper) =>
    h.assert_error({() ? => Regex("(\\d+")? })

primitive \nodoc\ _OptionBits
  """
  The PCRE2 bit for each option, written out here separately from the library.
  `all()` must list every member of `RegexCompileOption`. An option missing
  from it goes untested by every test built on `all()` or `subsets()`.
  """
  fun apply(option: RegexCompileOption): U32 =>
    match \exhaustive\ option
    | RegexCaseless => 0x00000008
    | RegexMultiline => 0x00000400
    | RegexDotAll => 0x00000020
    | RegexAnchored => 0x80000000
    | RegexEndAnchored => 0x20000000
    end

  fun all(): Array[RegexCompileOption] val =>
    [ RegexCaseless; RegexMultiline; RegexDotAll; RegexAnchored
      RegexEndAnchored ]

  fun subsets(): Array[Array[RegexCompileOption] val] val =>
    """
    Every subset of `all()`, the empty one included.
    """
    recover val
      let options = _OptionBits.all()
      let out = Array[Array[RegexCompileOption] val]
      var mask: USize = 0
      while mask < (USize(1) << options.size()) do
        let subset = recover iso Array[RegexCompileOption] end
        var i: USize = 0
        for option in options.values() do
          if (mask and (USize(1) << i)) != 0 then
            subset.push(option)
          end
          i = i + 1
        end
        out.push(consume subset)
        mask = mask + 1
      end
      out
    end

class \nodoc\ iso _TestCompileOptionBits is UnitTest
  """
  Each subset of options compiles with exactly its bits, UTF, and
  NEVER_BACKSLASH_C, in forward and reverse order, and with repeats.
  """
  fun name(): String => "regex/RegexCompileOption/bits"

  fun apply(h: TestHelper) ? =>
    let utf: U32 = 0x00080000
    let never_backslash_c: U32 = 0x00100000
    for subset in _OptionBits.subsets().values() do
      var expect = utf or never_backslash_c
      for option in subset.values() do
        expect = expect or _OptionBits(option)
      end
      let reversed = recover val subset.reverse() end
      let doubled = recover val subset.clone() .> append(subset) end
      let runs =
        [("plain", subset); ("reversed", reversed); ("doubled", doubled)]
      for (run, options) in runs.values() do
        for jit in [true; false].values() do
          let r = Regex("a", jit, options)?
          _CheckJit(h, r, jit)
          let what: String =
            "bits " + expect.string() + " " + run + ", jit=" + jit.string()
          h.assert_eq[U32](expect, r._arg_options(), what)
          r.dispose()
          h.assert_eq[U32](0, r._arg_options(), what + " after dispose")
        end
      end
    end

class \nodoc\ iso _TestCompileOptionBehavior is UnitTest
  """
  Each option changes what matches, against a control without it.
  """
  fun name(): String => "regex/RegexCompileOption/behavior"

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let j: String = "jit=" + jit.string()
      _CheckJit(h, Regex("abc", jit where options = [RegexCaseless])?, jit)
      h.assert_false(_ExpectBool(h, Regex("abc", jit)?.has_match("ABC"), j)?, j)
      h.assert_true(
        _ExpectBool(
          h,
          Regex("abc", jit where options = [RegexCaseless])?.has_match("ABC"),
          j)?,
        j)

      h.assert_false(_ExpectBool(h, Regex("^b", jit)?.has_match("a\nb"), j)?, j)
      h.assert_true(
        _ExpectBool(
          h,
          Regex("^b", jit where options = [RegexMultiline])?.has_match("a\nb"),
          j)?,
        j)

      h.assert_false(
        _ExpectBool(h, Regex("a.b", jit)?.has_match("a\nb"), j)?, j)
      h.assert_true(
        _ExpectBool(
          h,
          Regex("a.b", jit where options = [RegexDotAll])?.has_match("a\nb"),
          j)?,
        j)

      h.assert_eq[USize](
        1, _ExpectMatch(h, Regex("b", jit)?("ab"), j)?.start_pos(), j)
      let anchored = Regex("b", jit where options = [RegexAnchored])?
      h.assert_false(_ExpectBool(h, anchored.has_match("ab"), j)?, j)
      h.assert_eq[USize](
        1, _ExpectMatch(h, anchored("ab", 1), j)?.start_pos(), j)

      h.assert_true(_ExpectBool(h, Regex("a", jit)?.has_match("ab"), j)?, j)
      let end_anchored = Regex("a", jit where options = [RegexEndAnchored])?
      h.assert_false(_ExpectBool(h, end_anchored.has_match("ab"), j)?, j)
      h.assert_eq[USize](
        1, _ExpectMatch(h, end_anchored("ba"), j)?.start_pos(), j)
    end

class \nodoc\ iso _TestCompileOptionAnchors is UnitTest
  """
  The anchoring options apply to every search of matches, split, replace,
  apply at an offset and matches from an offset, and they anchor to
  the offset where the search starts and to the end of the subject, not to
  each line.
  """
  fun name(): String => "regex/RegexCompileOption/anchors"

  fun apply(h: TestHelper) ? =>
    let anchored: Array[RegexCompileOption] val = [RegexAnchored]
    let end_anchored: Array[RegexCompileOption] val = [RegexEndAnchored]
    let both: Array[RegexCompileOption] val = [RegexAnchored; RegexEndAnchored]
    let start_lines: Array[RegexCompileOption] val =
      [RegexAnchored; RegexMultiline]
    let end_lines: Array[RegexCompileOption] val =
      [RegexEndAnchored; RegexMultiline]
    for jit in [true; false].values() do
      let j: String = "jit=" + jit.string()
      let start = Regex("a", jit, anchored)?
      _CheckJit(h, start, jit)
      let xxb =
        _ExpectReplace(h, start.replace("aab", "x" where global = true), j)?
      h.assert_eq[String]("xxb", consume xxb, j)
      let b = Regex("b", jit, anchored)?
      h.assert_false(_ExpectBool(h, b.has_match("ab", 0), j)?, j)
      h.assert_true(_ExpectBool(h, b.has_match("ab", 1), j)?, j)
      h.assert_true(b.replace("ab", "x") is RegexNoMatch, j)
      let ax = _ExpectReplace(h, b.replace("ab", "x", 1), j)?
      h.assert_eq[String]("ax", consume ax, j)
      let runs = _Iterate(h, start.matches("aaba"), "aaba", j)?
      h.assert_array_eq[String](["0,1"; "1,2"], runs, j)
      h.assert_array_eq[String](
        [""; "a,b"],
        _ExpectSplit(h, Regex(",", jit, anchored)?.split(",a,b"), j)?,
        j)
      // With RegexAnchored, iteration stops after an empty match if no
      // non-empty match starts at the same offset.
      let stars =
        _Iterate(h, Regex("a*", jit, anchored)?.matches("aab"), "aab", j)?
      h.assert_array_eq[String](["0,2"; "2,2"], stars, j)
      // Even with RegexAnchored, \K can leave gaps between the reported
      // matches.
      let gaps = Regex("a\\Kb", jit, anchored)?.matches("abab")
      let k = _Iterate(h, gaps, "abab", j)?
      h.assert_array_eq[String](["1,2"; "3,4"], k, j)
      h.assert_array_eq[String](
        ["a,b"],
        _ExpectSplit(h, Regex(",", jit, end_anchored)?.split("a,b,"), j)?,
        j)

      let finish = Regex("a", jit, end_anchored)?
      _CheckJit(h, finish, jit)
      let last = _Iterate(h, finish.matches("aaa"), "aaa", j)?
      h.assert_array_eq[String](["2,3"], last, j)
      let aax =
        _ExpectReplace(h, finish.replace("aaa", "X" where global = true), j)?
      h.assert_eq[String]("aaX", consume aax, j)

      let whole = Regex("\\d+", jit, both)?
      h.assert_true(_ExpectBool(h, whole.has_match("123"), j)?, j)
      h.assert_false(_ExpectBool(h, whole.has_match("123abc"), j)?, j)
      h.assert_false(_ExpectBool(h, whole.has_match("abc123"), j)?, j)
      h.assert_false(_ExpectBool(h, whole.has_match("123\n"), j)?, j)
      h.assert_true(
        _ExpectBool(h, Regex("\\d+", jit, anchored)?.has_match("123abc"), j)?,
        j)

      // RegexAnchored anchors at the offset where the search starts, and
      // RegexEndAnchored at the end of the subject, not at the start or end of
      // a line. The assert_eq and the last assert_true show that
      // RegexMultiline is active.
      let start_b = Regex("^b", jit, start_lines)?
      h.assert_false(_ExpectBool(h, start_b.has_match("a\nb"), j)?, j)
      h.assert_eq[USize](
        2, _ExpectMatch(h, start_b("a\nb", 2), j)?.start_pos(), j)
      h.assert_false(
        _ExpectBool(h, Regex("a$", jit, end_lines)?.has_match("a\nb"), j)?, j)
      h.assert_true(
        _ExpectBool(h, Regex("^b", jit, end_lines)?.has_match("a\nb"), j)?, j)

      // With RegexAnchored, a MatchIterator's first search starts at its
      // offset.
      let from_one = Regex("b", jit, anchored)?.matches("abb", 1)
      h.assert_array_eq[String](
        ["1,2"; "2,3"], _Iterate(h, from_one, "abb", j)?, j)
      let from_zero = Regex("b", jit, anchored)?.matches("abb", 0)
      h.assert_eq[USize](0, _Iterate(h, from_zero, "abb", j)?.size(), j)
    end

class \nodoc\ iso _TestCompileOptionDocs is UnitTest
  """
  Checks claims made in the package and option docstrings, and checks that
  the listed patterns cannot turn off RegexAnchored or RegexEndAnchored.
  """
  fun name(): String => "regex/RegexCompileOption/docs"

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let j: String = "jit=" + jit.string()
      _CheckJit(h, Regex("abc", jit where options = [RegexDotAll])?, jit)
      // A pattern can turn off RegexCaseless, RegexMultiline and RegexDotAll.
      // The second alternative of each pattern shows that the option is set.
      let caseless =
        Regex("(?-i:abc)|xyz", jit where options = [RegexCaseless])?
      h.assert_false(_ExpectBool(h, caseless.has_match("ABC"), j)?, j)
      h.assert_true(_ExpectBool(h, caseless.has_match("XYZ"), j)?, j)
      let multiline =
        Regex("(?-m:^b)|^c", jit where options = [RegexMultiline])?
      h.assert_false(_ExpectBool(h, multiline.has_match("a\nb"), j)?, j)
      h.assert_true(_ExpectBool(h, multiline.has_match("a\nc"), j)?, j)
      let dotall = Regex("(?-s:a.b)|c.d", jit where options = [RegexDotAll])?
      h.assert_false(_ExpectBool(h, dotall.has_match("a\nb"), j)?, j)
      h.assert_true(_ExpectBool(h, dotall.has_match("c\nd"), j)?, j)
      // A setting at the end of a pattern has no effect.
      h.assert_false(
        _ExpectBool(h, Regex("a.b(?s)", jit)?.has_match("a\nb"), j)?, j)
      h.assert_true(
        _ExpectBool(h, Regex("(?s)a.b", jit)?.has_match("a\nb"), j)?, j)
      // (?i) in front of a start-of-pattern setting does not compile; the
      // option with a pattern that starts with the same setting does.
      h.assert_error({() ? => Regex("(?i)(*UCP)\\w+", jit)? }, j)
      h.assert_true(
        _ExpectBool(
          h,
          Regex("(*UCP)abc", jit where options = [RegexCaseless])?
            .has_match("ABC"),
          j)?,
        j)
      // (*UCP) can go in front of a pattern that starts with a setting.
      h.assert_true(
        _ExpectBool(h, Regex("(*UCP)(*CRLF)\\w$", jit)?.has_match("é"), j)?, j)
      // $ and \Z accept a newline at the end; \z does not.
      h.assert_true(
        _ExpectBool(h, Regex("abc$", jit)?.has_match("abc\n"), j)?, j)
      h.assert_true(
        _ExpectBool(h, Regex("\\Aabc\\Z", jit)?.has_match("abc\n"), j)?, j)
      h.assert_false(
        _ExpectBool(h, Regex("abc\\z", jit)?.has_match("abc\n"), j)?, j)
      // Caseless folds one character at a time, by Unicode rules.
      let strasse = Regex("straße", jit where options = [RegexCaseless])?
      h.assert_false(_ExpectBool(h, strasse.has_match("STRASSE"), j)?, j)
      h.assert_true(_ExpectBool(h, strasse.has_match("STRAßE"), j)?, j)
      h.assert_true(
        _ExpectBool(
          h,
          Regex("é", jit where options = [RegexCaseless])?.has_match("É"),
          j)?,
        j)
      let ascii_options: Array[RegexCompileOption] val =
        [RegexCaseless; RegexAnchored; RegexEndAnchored]
      let ascii = Regex("[a-z]+", jit, ascii_options)?
      h.assert_true(_ExpectBool(h, ascii.has_match("\u212A"), j)?, j)
      h.assert_true(_ExpectBool(h, ascii.has_match("\u017F"), j)?, j)
      let whole: Array[RegexCompileOption] val =
        [RegexAnchored; RegexEndAnchored]
      let both_cases = Regex("[A-Za-z]+", jit, whole)?
      h.assert_false(_ExpectBool(h, both_cases.has_match("\u212A"), j)?, j)
      h.assert_true(_ExpectBool(h, both_cases.has_match("Kelvin"), j)?, j)
      // RegexMultiline does not change \A, \Z or \z.
      let starts =
        Regex("\\Ab|a\\Z|a\\z", jit where options = [RegexMultiline])?
      h.assert_false(_ExpectBool(h, starts.has_match("a\nb"), j)?, j)
      h.assert_true(
        _ExpectBool(
          h,
          Regex("^b", jit where options = [RegexMultiline])?.has_match("a\nb"),
          j)?,
        j)
      // These patterns cannot turn off RegexAnchored or RegexEndAnchored. Each
      // control shows that the pattern matches without the option.
      let anchored: Array[RegexCompileOption] val = [RegexAnchored]
      let end_anchored: Array[RegexCompileOption] val = [RegexEndAnchored]
      for p in ["\\Ka"; "(?<=b)a"; "(*NO_START_OPT)a"; "x|a"].values() do
        h.assert_true(
          _ExpectBool(h, Regex(p, jit)?.has_match("ba"), p + " " + j)?,
          p + " " + j)
        h.assert_false(
          _ExpectBool(
            h, Regex(p, jit, anchored)?.has_match("ba"), p + " " + j)?,
          p + " " + j)
      end
      for p in ["a(*ACCEPT)b"; "a(?=b)"; "a\\K(?=b)"; "a|ab(*COMMIT)x"].values()
      do
        h.assert_true(
          _ExpectBool(h, Regex(p, jit)?.has_match("ab"), p + " " + j)?,
          p + " " + j)
        h.assert_false(
          _ExpectBool(
            h, Regex(p, jit, end_anchored)?.has_match("ab"), p + " " + j)?,
          p + " " + j)
      end
      // When (*ACCEPT) fires before the end of the subject, the match fails
      // at that start position. PCRE2's JIT gets this wrong; see
      // RegexEndAnchored.
      let accept = Regex("a*?b(*ACCEPT)|a*bc", jit, end_anchored)?
      h.assert_false(_ExpectBool(h, accept.has_match("abc"), j)?, j)
    end

class \nodoc\ iso _TestCompileOptionValidity is UnitTest
  """
  For these patterns, the options do not change whether the pattern compiles.
  """
  fun name(): String => "regex/RegexCompileOption/validity"

  fun apply(h: TestHelper) =>
    let patterns =
      [ "a"; ""; "^$"; "a|b"; "(a)(b)?"; "(?<n>a)\\k<n>"; "a#("; "( #)"
        "[a-z]+"; "\\d{2,3}"; "x*?"; "(?i)abc"; "(?-m)^a$"; "(?s:.)"
        "(*UCP)\\w"; "(*CRLF)a$"; "\\G\\s*"; "a\\Kb"; "(?=a)"; "(?<=a)b"
        "(?!a)"; "a++"; "(?>a+)"; "\\Qa.b\\E"; "\\x{e9}"; "\\p{L}"; "\\X"
        "\\R"; "\\bword\\b"; "(a|ab)(c|bcd)(d*)"; "(*COMMIT)a|b"; "(*F)|b"
        "\\z"; "\\Z"; "\\A"; "a{,3}"; "[[:alpha:]]"; "(?|(a)|(b))"
        "(?(1)a|b)"; "é+" ]
    for pattern in patterns.values() do
      for jit in [true; false].values() do
        let plain = try Regex(pattern, jit)?; true else false end
        for options in _OptionBits.subsets().values() do
          let what: String =
            pattern + " bits " + _CompileOptions.bits(options).string() +
            " jit=" + jit.string()
          let compiled = try Regex(pattern, jit, options)? end
          match compiled
          | let r: Regex => _CheckJit(h, r, jit)
          end
          h.assert_eq[Bool](plain, compiled isnt None, what)
        end
      end
    end

class \nodoc\ iso _TestCompileOptionInvalidUtf8 is UnitTest
  """
  A pattern that is not valid UTF-8 raises an error with every set of options.
  """
  fun name(): String => "regex/RegexCompileOption/invalid-utf8"

  fun apply(h: TestHelper) =>
    let pattern = recover val [as U8: 'a'; 0xFF] end
    h.assert_true(try Regex("a\u00FF")?; true else false end)
    for options in _OptionBits.subsets().values() do
      let bits: String = _CompileOptions.bits(options).string()
      h.assert_error({() ? => Regex(pattern, true, options)? }, bits)
    end

class \nodoc\ iso _TestCompileOptionModeOracle is UnitTest
  """
  `RegexCaseless`, `RegexMultiline` and `RegexDotAll` give the same matches as
  `(?i)`, `(?m)` and `(?s)` at the start of the pattern.
  """
  fun name(): String => "regex/RegexCompileOption/mode-oracle"

  fun apply(h: TestHelper) ? =>
    let patterns =
      [ "a"; "A"; "^a"; "a$"; "a.b"; "é"; "k"; "[a-z]+"; "^"; "$"; "."; "\\w" ]
    let subjects =
      _Subjects(["a"; "A"; "b"; "\n"; "é"; "É"; "K"; "\u212A"], 3)
    let modes: Array[(String, RegexCompileOption)] val =
      [("(?i)", RegexCaseless); ("(?m)", RegexMultiline); ("(?s)", RegexDotAll)]
    for p in patterns.values() do
      for jit in [true; false].values() do
        for (setting, mode) in modes.values() do
          let options: Array[RegexCompileOption] val = [mode]
          let option = Regex(p, jit, options)?
          let inline = Regex(setting + p, jit)?
          _CheckJit(h, option, jit)
          for s in subjects.values() do
            let what: String =
              setting + " " + p + " / " + s + " jit=" + jit.string()
            h.assert_array_eq[String](
              _Iterate(h, inline.matches(s), s, what)?,
              _Iterate(h, option.matches(s), s, what)?,
              what)
          end
        end
      end
    end

class \nodoc\ iso _TestCompileOptionSendable is UnitTest
  """
  A new `Regex` can be stored as `val` without options, as `iso` without
  options, and as `val` with options. This test fails to compile if a default
  argument is not sendable.
  """
  fun name(): String => "regex/RegexCompileOption/sendable"

  fun apply(h: TestHelper) ? =>
    let plain: Regex val = Regex("a")?
    let no_jit: Regex iso = Regex("a", false)?
    let caseless: Regex val = Regex("a" where options = [RegexCaseless])?
    h.assert_true(_ExpectBool(h, plain.has_match("a"))?)
    h.assert_true(_ExpectBool(h, (consume no_jit).has_match("a"))?)
    h.assert_true(_ExpectBool(h, caseless.has_match("A"))?)

class \nodoc\ iso _TestCompileOptionAnchorOracle is UnitTest
  """
  `RegexAnchored` gives the same results as `\G(?:...)` around the pattern,
  `RegexEndAnchored` the same as `(?:...)\z` around it, and both together the
  same as `\G(?:...)\z`, for `matches`, `split`, `matches` from an offset,
  `apply` at an offset and a global `replace` at an offset.
  """
  fun name(): String => "regex/RegexCompileOption/anchor-oracle"

  fun apply(h: TestHelper) ? =>
    let patterns =
      [ "a*"; "x?"; ","; "a\\Kb"; "a\\K"; "é\\K."; "(?=a)"; "b|ab"; "x*|ab"
        "a\\Ka"; "\\R"; "."; "a+?"; "(?<=a)b*" ]
    let subjects = _Subjects(["a"; "b"; ","; "\n"; "é"], 3)
    let anchored: Array[RegexCompileOption] val = [RegexAnchored]
    let end_anchored: Array[RegexCompileOption] val = [RegexEndAnchored]
    let both: Array[RegexCompileOption] val = [RegexAnchored; RegexEndAnchored]
    for p in patterns.values() do
      for jit in [true; false].values() do
        let cases =
          [ ("anchored", Regex(p, jit, anchored)?
              , Regex("\\G(?:" + p + ")", jit)?)
            ("end-anchored", Regex(p, jit, end_anchored)?
              , Regex("(?:" + p + ")\\z", jit)?)
            ("both", Regex(p, jit, both)?
              , Regex("\\G(?:" + p + ")\\z", jit)?) ]
        for (name', option, inline) in cases.values() do
          _CheckJit(h, option, jit)
          for s in subjects.values() do
            let what: String =
              name' + " " + p + " / " + s + " jit=" + jit.string()
            h.assert_array_eq[String](
              _Iterate(h, inline.matches(s), s, what)?,
              _Iterate(h, option.matches(s), s, what)?,
              what)
            h.assert_array_eq[String](
              _ExpectSplit(h, inline.split(s), what)?,
              _ExpectSplit(h, option.split(s), what)?,
              what)
            var off: USize = 0
            while off <= s.size().min(2) do
              let at: String = what + " offset " + off.string()
              let found_inline = _Found(inline, s, off)
              let found_option = _Found(option, s, off)
              h.assert_eq[String](found_inline, found_option, at)
              let hm_option: String =
                match \exhaustive\ option.has_match(s, off)
                | true => "match"
                | false => "none"
                | let err: RegexMatchError => _ErrorTag(err)
                end
              let expected_hm: String =
                match \exhaustive\ option(s, off)
                | let m: Match =>
                  m.dispose()
                  "match"
                | RegexNoMatch => "none"
                | let err: RegexMatchError => _ErrorTag(err)
                end
              h.assert_eq[String](expected_hm, hm_option, at + " has_match")
              h.assert_eq[String](
                _Replaced(inline, s, off), _Replaced(option, s, off), at)
              if _OnBoundary(s, off) then
                h.assert_array_eq[String](
                  _Iterate(h, inline.matches(s, off), s, at)?,
                  _Iterate(h, option.matches(s, off), s, at)?,
                  at)
                h.assert_array_eq[String](
                  _ExpectSplit(h, inline.split(s, off), at)?,
                  _ExpectSplit(h, option.split(s, off), at)?,
                  at)
              else
                let i_it = inline.matches(s, off)
                let o_it = option.matches(s, off)
                h.assert_true(i_it.has_next(), at + " inline mid has_next")
                h.assert_true(o_it.has_next(), at + " option mid has_next")
                h.assert_true(
                  i_it.next()? is RegexInvalidOffset, at + " inline mid iter")
                h.assert_true(
                  o_it.next()? is RegexInvalidOffset, at + " option mid iter")
                h.assert_true(
                  inline.split(s, off) is RegexInvalidOffset,
                  at + " inline mid split")
                h.assert_true(
                  option.split(s, off) is RegexInvalidOffset,
                  at + " option mid split")
              end
              off = off + 1
            end
          end
        end
      end
    end

primitive \nodoc\ _ErrorTag
  fun apply(err: RegexReplaceError): String =>
    match \exhaustive\ err
    | RegexDisposed => "disposed"
    | RegexInvalidOffset => "invalid-offset"
    | RegexInvalidUtf8 => "invalid-utf8"
    | RegexLimitExceeded => "limit"
    | RegexEngineError => "engine"
    | RegexInvalidReplacement => "invalid-replacement"
    end

primitive \nodoc\ _Found
  """
  The positions of the match at `offset` as "start,end", "none", or an error
  tag.
  """
  fun apply(r: Regex, subject: String, offset: USize): String =>
    match \exhaustive\ r(subject, offset)
    | let m: Match =>
      let found: String =
        m.start_pos().string() + "," + m.end_pos_exclusive().string()
      m.dispose()
      found
    | RegexNoMatch => "none"
    | let err: RegexMatchError => _ErrorTag(err)
    end

primitive \nodoc\ _Replaced
  """
  The result of a global replace with "X" from `offset`, "none", or an error
  tag.
  """
  fun apply(r: Regex, subject: String, offset: USize): String =>
    match \exhaustive\ r.replace(subject, "X", offset where global = true)
    | let s: String iso => consume s
    | RegexNoMatch => "none"
    | let err: RegexReplaceError => _ErrorTag(err)
    end

class \nodoc\ iso _TestIndex is UnitTest
  fun name(): String => "regex/Regex.index"

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      let named = Regex("(?<year>\\d+)-(?<month>\\d+)", jit)?
      _CheckJit(h, named, jit)
      h.assert_eq[USize](
        1, _ExpectIndex(h, named.index("year"), "year" + tag')?, "year" + tag')
      h.assert_eq[USize](
        2,
        _ExpectIndex(h, named.index("month"), "month" + tag')?,
        "month" + tag')
      let sliced = "year-month".trim(0, 4)
      h.assert_false(sliced.is_null_terminated(), "sliced not nul" + tag')
      h.assert_eq[USize](
        1,
        _ExpectIndex(h, named.index(sliced), "trimmed" + tag')?,
        "trimmed" + tag')
      h.assert_true(
        named.index("missing") is RegexCaptureNotFound, "missing" + tag')
      h.assert_true(named.index("") is RegexCaptureNotFound, "empty" + tag')
      h.assert_true(
        named.index("year\0") is RegexCaptureNotFound, "trailing nul" + tag')
      h.assert_true(
        named.index("year\0extra") is RegexCaptureNotFound,
        "embedded nul" + tag')

      let mixed = Regex("(\\d+)-(?<month>\\d+)-(\\d+)-(?<day>\\d+)", jit)?
      _CheckJit(h, mixed, jit)
      let month_idx = _ExpectIndex(h, mixed.index("month"), "month" + tag')?
      let day_idx = _ExpectIndex(h, mixed.index("day"), "day" + tag')?
      h.assert_eq[USize](2, month_idx, "mixed month" + tag')
      h.assert_eq[USize](4, day_idx, "mixed day" + tag')
      let m = _ExpectMatch(h, mixed("2026-12-00-02"), "mixed" + tag')?
      h.assert_eq[String]("12", m(month_idx.u32())?, "apply month" + tag')
      h.assert_eq[String](
        m.find("month")?, m(month_idx.u32())?, "find month" + tag')
      h.assert_eq[String]("02", m(day_idx.u32())?, "apply day" + tag')
      h.assert_eq[String](m.find("day")?, m(day_idx.u32())?, "find day" + tag')
      m.dispose()

      let branch_reset = Regex("(?|(?<x>a)|(?<x>b))", jit)?
      _CheckJit(h, branch_reset, jit)
      h.assert_eq[USize](
        1,
        _ExpectIndex(h, branch_reset.index("x"), "branch reset" + tag')?,
        "branch reset" + tag')

      let unnamed = Regex("(\\d+)", jit)?
      _CheckJit(h, unnamed, jit)
      h.assert_true(
        unnamed.index("x") is RegexCaptureNotFound, "no named captures" + tag')

      let dup = Regex("(?J)(?<x>a)(?<y>b)|(?<x>c)", jit)?
      _CheckJit(h, dup, jit)
      h.assert_true(
        dup.index("x") is RegexDuplicateCaptureName, "duplicate name" + tag')
      h.assert_eq[USize](
        2,
        _ExpectIndex(h, dup.index("y"), "unique under (?J)" + tag')?,
        "unique under (?J)" + tag')

      let disposed = Regex("(?<year>\\d+)", jit)?
      _CheckJit(h, disposed, jit)
      h.assert_eq[USize](
        1,
        _ExpectIndex(h, disposed.index("year"), "before dispose" + tag')?,
        "before dispose" + tag')
      disposed.dispose()
      h.assert_true(
        disposed.index("year") is RegexDisposed, "after dispose" + tag')
    end

class \nodoc\ iso _TestSplitDispose is UnitTest
  fun name(): String => "regex/Regex.split/dispose"

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()
      let r = Regex(",", jit)?
      _CheckJit(h, r, jit)
      h.assert_array_eq[String](
        ["a"; "b"],
        _ExpectSplit(h, r.split("a,b"), "before" + tag')?,
        "before" + tag')
      r.dispose()
      h.assert_true(r.split("a,b") is RegexDisposed, "non-empty" + tag')
      h.assert_true(r.split("") is RegexDisposed, "empty" + tag')
      h.assert_true(r.split("a,b", 5) is RegexDisposed, "past end" + tag')
    end

class \nodoc\ iso _TestSplitReuse is UnitTest
  fun name(): String => "regex/Regex.split/reuse"

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      // Conditional pattern depends on group 1 to verify capture state does
      // not leak from one match into the next when match data is reused.
      let opt = Regex(",(x)?,(?(1)y|z)", jit)?
      _CheckJit(h, opt, jit)
      h.assert_array_eq[String](
        ["a"; "b"; "c"; "d"],
        _ExpectSplit(h, opt.split("a,x,yb,,zc,x,yd"), "optional" + tag')?,
        "optional" + tag')

      let keep = Regex("a\\Kb", jit)?
      _CheckJit(h, keep, jit)
      h.assert_array_eq[String](
        ["xa"; "ya"; "z"],
        _ExpectSplit(h, keep.split("xabyabz"), "keep" + tag')?,
        "keep" + tag')

      // Distinct pieces with a trailing non-matching tail so every iteration's
      // offsets and the final no-match exit are checked.
      let count: USize = 100
      let subject: String =
        recover val
          let buf = String(count * 4)
          var i: USize = 0
          while i < count do
            if i > 0 then buf.push(',') end
            buf.append(i.string())
            i = i + 1
          end
          buf
        end
      let comma = Regex(",", jit)?
      _CheckJit(h, comma, jit)
      let parts: Array[String] val =
        _ExpectSplit(h, comma.split(subject), "count" + tag')?
      h.assert_eq[USize](count, parts.size(), "count" + tag')
      var idx: USize = 0
      while idx < count do
        h.assert_eq[String](idx.string(), parts(idx)?, "piece" + tag')
        idx = idx + 1
      end
    end

class \nodoc\ iso _TestSplitAllocations is UnitTest
  """
  Verifies via a PCRE2 custom allocator that `Regex.split` performs zero
  allocations when `offset >= subject.size()`, allocates O(1) match data
  blocks regardless of match count, frees every block before returning, and
  returns `RegexEngineError` if match data allocation fails.
  """
  fun name(): String => "regex/Regex.split/allocations"

  fun apply(h: TestHelper) ? =>
    let alloc_fn =
      @{(size: USize, data: _AllocCounter ref): Pointer[U8] =>
        if data.fail then
          return Pointer[U8]
        end
        data.allocs = data.allocs + 1
        @malloc(size)
      }
    let free_fn =
      @{(ptr: Pointer[U8], data: _AllocCounter ref) =>
        if not ptr.is_null() then
          data.frees = data.frees + 1
          @free(ptr)
        end
      }

    let stats: _AllocCounter ref = _AllocCounter
    let gctx = @pcre2_general_context_create_8(alloc_fn, free_fn, stats)
    if not h.assert_false(gctx.is_null(), "general context created") then
      error
    end
    let cctx = @pcre2_compile_context_create_8(gctx)
    if not h.assert_false(cctx.is_null(), "compile context created") then
      @pcre2_general_context_free_8(gctx)
      error
    end

    try
      for jit in [true; false].values() do
        let tag': String = " jit=" + jit.string()
        let r = Regex._create_with_ccontext(",", jit, cctx)?
        try
          _CheckJit(h, r, jit)

          stats.reset()
          h.assert_array_eq[String](
            Array[String],
            _ExpectSplit(h, r.split(""), "empty" + tag')?,
            "empty" + tag')
          h.assert_eq[USize](0, stats.allocs, "empty allocs" + tag')
          h.assert_eq[USize](0, stats.frees, "empty frees" + tag')

          stats.reset()
          h.assert_array_eq[String](
            Array[String],
            _ExpectSplit(h, r.split("a,b", 3), "at end" + tag')?,
            "at end" + tag')
          h.assert_eq[USize](0, stats.allocs, "at end allocs" + tag')
          h.assert_eq[USize](0, stats.frees, "at end frees" + tag')

          stats.reset()
          h.assert_true(
            r.split("a,b", 4) is RegexInvalidOffset, "size+1" + tag')
          h.assert_eq[USize](0, stats.allocs, "size+1 allocs" + tag')
          h.assert_eq[USize](0, stats.frees, "size+1 frees" + tag')

          stats.reset()
          h.assert_true(
            r.split("a,b", 5) is RegexInvalidOffset, "past end" + tag')
          h.assert_eq[USize](0, stats.allocs, "past end allocs" + tag')
          h.assert_eq[USize](0, stats.frees, "past end frees" + tag')

          stats.reset()
          h.assert_array_eq[String](
            ["a"; "b"],
            _ExpectSplit(h, r.split("a,b"), "one" + tag')?,
            "one" + tag')
          let one_allocs = stats.allocs
          h.assert_true(one_allocs > 0, "one allocs > 0" + tag')
          h.assert_eq[USize](one_allocs, stats.frees, "one freed" + tag')

          let fifty_tail: String = ("a," * 50) + "z"
          stats.reset()
          let parts_tail: Array[String] val =
            _ExpectSplit(h, r.split(fifty_tail), "fifty tail" + tag')?
          h.assert_eq[USize](51, parts_tail.size(), "fifty tail count" + tag')
          h.assert_eq[USize](one_allocs, stats.allocs, "fifty tail O(1)" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "fifty tail freed" + tag')

          let fifty_end: String = "a," * 50
          stats.reset()
          let parts_end: Array[String] val =
            _ExpectSplit(h, r.split(fifty_end), "fifty end" + tag')?
          h.assert_eq[USize](50, parts_end.size(), "fifty end count" + tag')
          h.assert_eq[USize](one_allocs, stats.allocs, "fifty end O(1)" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "fifty end freed" + tag')

          stats.reset()
          stats.fail = true
          h.assert_true(r.split("a,b") is RegexEngineError, "split oom" + tag')
          h.assert_true(r("a,b") is RegexEngineError, "apply oom" + tag')
          stats.fail = false
        else
          error
        then
          r.dispose()
        end
      end
    else
      error
    then
      @pcre2_compile_context_free_8(cctx)
      @pcre2_general_context_free_8(gctx)
    end

class \nodoc\ iso _TestNeverBackslashC is UnitTest
  """
  Patterns using `\C` fail to compile under every option subset and constructor.
  Literal `\C` forms compile and match.
  """
  fun name(): String => "regex/Regex.create/never-backslash-c"

  fun apply(h: TestHelper) ? =>
    let cctx = @pcre2_compile_context_create_8(Pointer[U8])
    h.assert_false(cctx.is_null(), "compile context created")
    for jit in [true; false].values() do
      h.assert_error(
        {() ? => Regex._create_with_ccontext("\\C", jit, cctx)? },
        "with ccontext jit=" + jit.string())
    end
    @pcre2_compile_context_free_8(cctx)

    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      for options in _OptionBits.subsets().values() do
        let what: String =
          "bits=" + _CompileOptions.bits(options).string() + tag'
        h.assert_error({() ? => Regex("\\C", jit, options)? }, what)
      end

      h.assert_error({() ? => Regex("(\\C)", jit)? }, "group" + tag')
      h.assert_error({() ? => Regex("a\\Cb", jit)? }, "embedded" + tag')
      h.assert_error(
        {() ? => Regex("(?=[\\x{80}-\\x{7FF}])(\\C)(\\C)", jit)? },
        "lookahead idiom" + tag')
      h.assert_error(
        {() ? => Regex._create_allow_lookaround_bsk("\\C", jit)? },
        "lookaround bsk" + tag')

      let escaped = Regex("\\\\C", jit)?
      _CheckJit(h, escaped, jit)
      h.assert_true(
        _ExpectBool(h, escaped.has_match("\\C"), "escaped" + tag')?,
        "escaped matches literal" + tag')
      h.assert_false(
        _ExpectBool(h, escaped.has_match("é"), "escaped utf8" + tag')?,
        "escaped rejects utf8" + tag')
      escaped.dispose()

      let quoted = Regex("\\Q\\C\\E", jit)?
      _CheckJit(h, quoted, jit)
      h.assert_true(
        _ExpectBool(h, quoted.has_match("\\C"), "quoted" + tag')?,
        "quoted matches literal" + tag')
      h.assert_false(
        _ExpectBool(h, quoted.has_match("é"), "quoted utf8" + tag')?,
        "quoted rejects utf8" + tag')
      quoted.dispose()
    end

class \nodoc\ iso _TestNoJitVerb is UnitTest
  """
  Patterns that use `(*NO_JIT)` have `_jit_active()` false and match through
  every operation and constructor when `jit` is true or false. Disposing a
  JIT-compiled `Regex` also makes `_jit_active()` false.
  """
  fun name(): String => "regex/Regex/no-jit-verb"

  fun apply(h: TestHelper) ? =>
    let ctrl = Regex("a", true)?
    _CheckJit(h, ctrl, true)
    ctrl.dispose()
    h.assert_false(ctrl._jit_active(), "disposed control jit active")

    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      let r = Regex("(*NO_JIT)a", jit)?
      h.assert_false(r._jit_active(), "no-jit active" + tag')
      h.assert_true(
        _ExpectBool(h, r.has_match("a"), "has_match" + tag')?,
        "has_match match" + tag')
      h.assert_false(
        _ExpectBool(h, r.has_match("b"), "has_match no" + tag')?,
        "has_match no match" + tag')

      let m = _ExpectMatch(h, r("ba"), "apply" + tag')?
      h.assert_eq[String]("a", m(0)?, "apply text" + tag')
      h.assert_eq[USize](1, m.start_pos(), "apply pos" + tag')
      m.dispose()

      h.assert_array_eq[String](
        ["0,1"; "2,3"],
        _Iterate(h, r.matches("aba"), "aba", "matches" + tag')?,
        "matches" + tag')
      h.assert_array_eq[String](
        ["x"; "y"; "z"],
        _ExpectSplit(h, r.split("xayaz"), "split" + tag')?,
        "split" + tag')
      let replaced =
        _ExpectReplace(
          h, r.replace("aba", "x" where global = true), "replace" + tag')?
      h.assert_eq[String]("xbx", consume replaced, "replace" + tag')
      r.dispose()

      let caseless = Regex("(*NO_JIT)a", jit where options = [RegexCaseless])?
      h.assert_false(caseless._jit_active(), "caseless jit" + tag')
      h.assert_true(
        _ExpectBool(h, caseless.has_match("A"), "caseless" + tag')?,
        "caseless match" + tag')
      caseless.dispose()

      let bsk = Regex._create_allow_lookaround_bsk("(*NO_JIT)(?=ab\\K)", jit)?
      h.assert_false(bsk._jit_active(), "bsk jit" + tag')
      h.assert_true(
        _ExpectBool(h, bsk.has_match("ab"), "bsk" + tag')?, "bsk match" + tag')
      bsk.dispose()
    end

    let cctx = @pcre2_compile_context_create_8(Pointer[U8])
    h.assert_false(cctx.is_null(), "compile context created")
    try
      for jit in [true; false].values() do
        let tag': String = " jit=" + jit.string()
        let rc = Regex._create_with_ccontext("(*NO_JIT)a", jit, cctx)?
        h.assert_false(rc._jit_active(), "ccontext jit" + tag')
        h.assert_true(
          _ExpectBool(h, rc.has_match("a"), "ccontext" + tag')?,
          "ccontext match" + tag')
        rc.dispose()
      end
    else
      @pcre2_compile_context_free_8(cctx)
      error
    end
    @pcre2_compile_context_free_8(cctx)

class \nodoc\ iso _TestInvalidUtf8AndOffset is UnitTest
  """
  JIT and interpreter matching report the same `RegexInvalidUtf8` and
  `RegexInvalidOffset` errors on invalid UTF-8 subjects, out-of-range offsets,
  and mid-character offsets. `MatchIterator` and `Regex.split` match valid
  suffixes past an invalid prefix unless a lookbehind reads an invalid byte,
  and complete on 10,000 matches.
  """
  fun name(): String => "regex/Regex/invalid-utf8-and-offset"

  fun apply(h: TestHelper) ? =>
    let bad_ff_a_bytes = recover val [as U8: 0xFF; 'a'] end
    let bad_ff_a = String.from_array(bad_ff_a_bytes)
    let bad_f0_bytes = recover val [as U8: 0xF0] end
    let bad_f0 = String.from_array(bad_f0_bytes)
    let bad_tail =
      String.from_array(recover val [as U8: 'a'; ','; 'b'; 0xFF] end)
    let bad_prefix =
      String.from_array(recover val [as U8: 0xFF; 'a'; ','; 'b'; ','; 'c'] end)
    let bad_prefix2 =
      String.from_array(
        recover val [as U8: 0xFF; 'x'; 'a'; ','; 'b'; ','; 'c'] end)
    let huge: USize = USize.max_value() / 2
    let many: String = "a," * 10_000

    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      let ra = Regex("a", jit)?
      _CheckJit(h, ra, jit)
      h.assert_true(
        ra.has_match(bad_ff_a_bytes) is RegexInvalidUtf8,
        "has_match invalid utf8" + tag')
      h.assert_true(
        ra(bad_ff_a_bytes) is RegexInvalidUtf8, "apply invalid utf8" + tag')
      _AssertIterErr(
        h,
        ra.matches(bad_ff_a),
        RegexInvalidUtf8,
        "matches invalid utf8" + tag')?
      h.assert_true(
        ra.split(bad_ff_a) is RegexInvalidUtf8, "split invalid utf8" + tag')

      h.assert_true(ra("ab", 3) is RegexInvalidOffset, "apply past end" + tag')
      _AssertIterErr(
        h, ra.matches("ab", 100), RegexInvalidOffset, "iter past end" + tag')?
      h.assert_true(
        ra.split("ab", 100) is RegexInvalidOffset, "split past end" + tag')

      h.assert_true(ra("éa", 1) is RegexInvalidOffset, "apply mid char" + tag')
      _AssertIterErr(
        h, ra.matches("éa", 1), RegexInvalidOffset, "iter mid char" + tag')?
      h.assert_true(
        ra.split("éa", 1) is RegexInvalidOffset, "split mid char" + tag')
      ra.dispose()

      let rempty = Regex("", jit)?
      _CheckJit(h, rempty, jit)
      let at_end =
        _ExpectMatch(h, rempty("ab", 2), "empty apply at size" + tag')?
      h.assert_eq[USize](2, at_end.start_pos(), "empty apply at size" + tag')
      at_end.dispose()
      let empty_at_end =
        _Iterate(h, rempty.matches("ab", 2), "ab", "empty end" + tag')?
      h.assert_array_eq[String](
        ["2,2"], empty_at_end, "empty iter at size" + tag')
      h.assert_true(
        rempty("ab", 3) is RegexInvalidOffset, "empty apply size+1" + tag')
      h.assert_true(
        rempty("ab", 100) is RegexInvalidOffset, "empty apply 100" + tag')
      _AssertIterErr(
        h,
        rempty.matches("ab", 3),
        RegexInvalidOffset,
        "empty iter size+1" + tag')?
      _AssertIterErr(
        h,
        rempty.matches("ab", 100),
        RegexInvalidOffset,
        "empty iter 100" + tag')?
      rempty.dispose()

      for p in ["(*UCP)\\w"; "\\X"].values() do
        let ru = Regex(p, jit)?
        _CheckJit(h, ru, jit)
        let what: String = p + tag'
        h.assert_true(
          ru.has_match(bad_f0_bytes) is RegexInvalidUtf8,
          "has_match f0 " + what)
        h.assert_true(ru(bad_f0_bytes) is RegexInvalidUtf8, "apply f0 " + what)
        _AssertIterErr(
          h, ru.matches(bad_f0), RegexInvalidUtf8, "matches f0 " + what)?
        h.assert_true(ru.split(bad_f0) is RegexInvalidUtf8, "split f0 " + what)
        ru.dispose()
      end

      let rlb = Regex("(?<=.)", jit)?
      _CheckJit(h, rlb, jit)
      h.assert_true(
        rlb("ab", huge) is RegexInvalidOffset, "apply huge offset" + tag')
      _AssertIterErr(
        h,
        rlb.matches("ab", huge),
        RegexInvalidOffset,
        "iter huge offset" + tag')?
      rlb.dispose()

      let comma = Regex(",", jit)?
      _CheckJit(h, comma, jit)
      _AssertIterErr(
        h,
        comma.matches(bad_tail),
        RegexInvalidUtf8,
        "matches invalid tail" + tag')?
      h.assert_true(
        comma.split(bad_tail) is RegexInvalidUtf8, "split invalid tail" + tag')
      h.assert_array_eq[String](
        ["a"; "b"; "c"],
        _ExpectSplit(h, comma.split(bad_prefix, 1), "valid suffix" + tag')?,
        "split valid suffix" + tag')

      // Exercises multi-match iteration at scale without wall-clock assertions.
      let it_many = comma.matches(many)
      var count: USize = 0
      while it_many.has_next() do
        let m = _ExpectIterMatch(h, it_many.next()?, "many" + tag')?
        h.assert_eq[USize]((count * 2) + 1, m.start_pos(), "many pos" + tag')
        m.dispose()
        count = count + 1
      end
      h.assert_eq[USize](10_000, count, "many matches" + tag')
      let parts: Array[String] val =
        _ExpectSplit(h, comma.split(many), "many split" + tag')?
      h.assert_eq[USize](10_000, parts.size(), "many split" + tag')
      for part in parts.values() do
        h.assert_eq[String]("a", part, "many piece" + tag')
      end
      comma.dispose()

      let ralpha = Regex("[a-z]", jit)?
      _CheckJit(h, ralpha, jit)
      h.assert_true(
        _ExpectBool(h, ralpha.has_match(bad_prefix, 1), "hm suffix" + tag')?,
        "hm suffix" + tag')
      let suffix_matches =
        _Iterate(
          h, ralpha.matches(bad_prefix, 1), bad_prefix, "suffix" + tag')?
      h.assert_array_eq[String](
        ["1,2"; "3,4"; "5,6"], suffix_matches, "iter valid suffix" + tag')
      let rep_suf_s =
        _ExpectReplace(
          h, ralpha.replace(bad_prefix, "X", 1), "rep suffix s" + tag')?
      h.assert_array_eq[U8](
        [as U8: 0xFF; 'X'; ','; 'b'; ','; 'c'],
        (consume rep_suf_s).array(),
        "rep suffix s" + tag')
      let rep_suf_g =
        _ExpectReplace(
          h,
          ralpha.replace(bad_prefix, "X", 1 where global = true),
          "rep suffix g" + tag')?
      h.assert_array_eq[U8](
        [as U8: 0xFF; 'X'; ','; 'X'; ','; 'X'],
        (consume rep_suf_g).array(),
        "rep suffix g" + tag')
      ralpha.dispose()

      let rlb_ab = Regex("(?<=.)[ab]", jit)?
      _CheckJit(h, rlb_ab, jit)
      h.assert_true(
        rlb_ab.has_match(bad_prefix, 1) is RegexInvalidUtf8,
        "lb reaches invalid has_match" + tag')
      h.assert_true(
        rlb_ab(bad_prefix, 1) is RegexInvalidUtf8,
        "lb reaches invalid apply" + tag')
      _AssertIterErr(
        h,
        rlb_ab.matches(bad_prefix, 1),
        RegexInvalidUtf8,
        "lb reaches invalid iter" + tag')?
      h.assert_true(
        rlb_ab.split(bad_prefix, 1) is RegexInvalidUtf8,
        "lb bad split" + tag')
      h.assert_true(
        rlb_ab.replace(bad_prefix, "X", 1) is RegexInvalidUtf8,
        "lb bad replace single" + tag')
      h.assert_true(
        rlb_ab.replace(bad_prefix, "X", 1 where global = true) is
          RegexInvalidUtf8,
        "lb bad replace global" + tag')
      h.assert_true(
        _ExpectBool(h, rlb_ab.has_match(bad_prefix2, 2), "lb ok hm" + tag')?,
        "lb ok hm" + tag')
      let lb_ok_matches =
        _Iterate(
          h, rlb_ab.matches(bad_prefix2, 2), bad_prefix2, "lb ok" + tag')?
      h.assert_array_eq[String](
        ["2,3"; "4,5"], lb_ok_matches, "lb skips invalid iter" + tag')
      let lb_rep_s =
        _ExpectReplace(
          h, rlb_ab.replace(bad_prefix2, "X", 2), "lb ok rep s" + tag')?
      h.assert_array_eq[U8](
        [as U8: 0xFF; 'x'; 'X'; ','; 'b'; ','; 'c'],
        (consume lb_rep_s).array(),
        "lb ok rep s" + tag')
      let lb_rep_g =
        _ExpectReplace(
          h,
          rlb_ab.replace(bad_prefix2, "X", 2 where global = true),
          "lb ok rep g" + tag')?
      h.assert_array_eq[U8](
        [as U8: 0xFF; 'x'; 'X'; ','; 'X'; ','; 'c'],
        (consume lb_rep_g).array(),
        "lb ok rep g" + tag')
      rlb_ab.dispose()

      let rlb_comma = Regex("(?<=.),", jit)?
      _CheckJit(h, rlb_comma, jit)
      h.assert_array_eq[String](
        ["a"; "b"; "c"],
        _ExpectSplit(h, rlb_comma.split(bad_prefix2, 2), "lb ok split" + tag')?,
        "lb ok split" + tag')
      rlb_comma.dispose()
    end

primitive \nodoc\ _AssertRawJitStackLimit
  """
  Verifies that a raw JIT match of `pattern` against `subject` returns
  `PCRE2_ERROR_JIT_STACKLIMIT` when PCRE2 has JIT support.
  """
  fun apply(
    h: TestHelper,
    pattern: String,
    subject: String,
    what: String,
    options: U32 = 0)
  =>
    if not _JitAvailable() then return end
    let code = _Compile(pattern, 0)
    h.assert_false(code.is_null(), "raw compile " + what)
    let jrc = @pcre2_jit_compile_8(code, _PCRE2.jit_complete())
    h.assert_eq[I32](0, jrc, "raw jit compile " + what)
    let m = @pcre2_match_data_create_from_pattern_8(code, Pointer[U8])
    h.assert_false(m.is_null(), "raw match data " + what)
    let rc =
      @pcre2_match_8(
        code, subject.cpointer(), subject.size(), 0, options, m, Pointer[U8])
    @pcre2_match_data_free_8(m)
    @pcre2_code_free_8(code)
    h.assert_eq[I32](_PCRE2.err_jit_stacklimit(), rc, "raw stacklimit " + what)

class \nodoc\ iso _TestJitStackLimit is UnitTest
  """
  Matching and replacement return the same results whether `jit` is true or
  false when backtracking exceeds PCRE2's default JIT stack.
  """
  fun name(): String => "regex/Regex/jit-stack-limit"

  fun apply(h: TestHelper) ? =>
    let a1600: String = "a" * 1600
    let subj: String = a1600 + "c"
    let two: String = subj + subj
    let delimited: String = "x" + subj + "y" + subj + "z"
    let nullable_split_subj: String = "x" + subj + "y"
    let expand_val: String = "0" * 4000
    let expand_two: String = "0" * 8000
    let bad: String = a1600 + "x"
    let words_text: String = ("ab " * 999) + "ab"

    _AssertRawJitStackLimit(h, "(a|b)*c", subj, "(a|b)*c")
    _AssertRawJitStackLimit(h, "^(a|b)*$", a1600, "^(a|b)*$ match")
    _AssertRawJitStackLimit(h, "^(a|b)*$", bad, "^(a|b)*$ nomatch")
    _AssertRawJitStackLimit(h, "^(\\w+\\s?)*$", words_text, "words")
    _AssertRawJitStackLimit(
      h,
      "|(a|b)*c",
      subj,
      "nullable not_empty_atstart",
      _PCRE2.not_empty_atstart())
    _AssertRawJitStackLimit(
      h,
      "|(a|b)*c",
      nullable_split_subj,
      "nullable not_empty",
      _PCRE2.not_empty())

    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      let r = Regex("(a|b)*c", jit)?
      _CheckJit(h, r, jit)
      h.assert_true(
        _ExpectBool(h, r.has_match(subj), "has_match" + tag')?,
        "has_match match" + tag')

      let m = _ExpectMatch(h, r(subj), "apply" + tag')?
      h.assert_eq[String](subj, m(0)?, "apply whole" + tag')
      h.assert_eq[String]("a", m(1)?, "apply group 1" + tag')
      m.dispose()

      let two_matches = _Iterate(h, r.matches(two), two, "matches" + tag')?
      h.assert_array_eq[String](
        ["0,1601"; "1601,3202"], two_matches, "matches" + tag')
      h.assert_array_eq[String](
        ["x"; "y"; "z"],
        _ExpectSplit(h, r.split(delimited), "split" + tag')?,
        "split" + tag')

      let shrunk =
        _ExpectReplace(h, r.replace(subj, "X"), "replace shrink" + tag')?
      h.assert_eq[String]("X", consume shrunk, "replace shrink" + tag')
      let expanded =
        _ExpectReplace(
          h, r.replace(subj, expand_val), "replace expand" + tag')?
      h.assert_eq[String](expand_val, consume expanded, "replace expand" + tag')
      let single_self =
        _ExpectReplace(h, r.replace(subj, "$0"), "replace single $0" + tag')?
      h.assert_eq[String](subj, consume single_self, "replace single $0" + tag')
      let single_self_arr =
        _ExpectReplaceBytes(
          h,
          r.replace[Array[U8] iso](subj, "$0"),
          "replace single $0 arr" + tag')?
      h.assert_array_eq[U8](
        subj.array(), consume single_self_arr, "replace single $0 arr" + tag')
      let single_dup =
        _ExpectReplace(
          h, r.replace(subj, "$0$0"), "replace single $0$0" + tag')?
      h.assert_eq[String](two, consume single_dup, "replace single $0$0" + tag')
      let single_dup_arr =
        _ExpectReplaceBytes(
          h,
          r.replace[Array[U8] iso](subj, "$0$0"),
          "replace single $0$0 arr" + tag')?
      h.assert_array_eq[U8](
        two.array(), consume single_dup_arr, "replace single $0$0 arr" + tag')
      let global_shrunk =
        _ExpectReplace(
          h, r.replace(two, "X" where global = true), "replace global" + tag')?
      h.assert_eq[String]("XX", consume global_shrunk, "replace global" + tag')
      let global_self =
        _ExpectReplace(
          h, r.replace(subj, "$0" where global = true), "replace $0" + tag')?
      h.assert_eq[String](subj, consume global_self, "replace $0" + tag')
      let match_then_nomatch =
        _ExpectReplace(
          h,
          r.replace("c" + bad, "X" where global = true),
          "replace match+nomatch" + tag')?
      h.assert_eq[String](
        "X" + bad, consume match_then_nomatch, "replace match+nomatch" + tag')
      let grow_then_limit =
        _ExpectReplace(
          h,
          r.replace("c" + subj, expand_val where global = true),
          "replace grow then limit" + tag')?
      h.assert_eq[String](
        expand_two, consume grow_then_limit, "replace grow then limit" + tag')
      let second_tpl_exp: String = "[c][" + subj + "]"
      let second_tpl =
        _ExpectReplace(
          h,
          r.replace("c" + subj, "[$0]" where global = true),
          "replace 2nd tpl" + tag')?
      h.assert_eq[String](
        second_tpl_exp, consume second_tpl, "replace 2nd tpl" + tag')
      let second_tpl_arr =
        _ExpectReplaceBytes(
          h,
          r.replace[Array[U8] iso]("c" + subj, "[$0]" where global = true),
          "replace 2nd tpl arr" + tag')?
      h.assert_array_eq[U8](
        second_tpl_exp.array(),
        consume second_tpl_arr,
        "replace 2nd tpl arr" + tag')
      r.dispose()

      let nullable = Regex("|(a|b)*c", jit)?
      _CheckJit(h, nullable, jit)
      let null_matches =
        _Iterate(h, nullable.matches(subj), subj, "nullable matches" + tag')?
      h.assert_array_eq[String](
        ["0,0"; "0,1601"; "1601,1601"], null_matches, "nullable matches" + tag')
      h.assert_array_eq[String](
        ["x"; "y"],
        _ExpectSplit(
          h, nullable.split(nullable_split_subj), "nullable split" + tag')?,
        "nullable split" + tag')
      let null_replaced =
        _ExpectReplace(
          h,
          nullable.replace(subj, "X" where global = true),
          "nullable repl" + tag')?
      h.assert_eq[String]("XXX", consume null_replaced, "nullable repl" + tag')
      let null_tpl_exp: String = "[][" + subj + "][]"
      let null_tpl =
        _ExpectReplace(
          h,
          nullable.replace(subj, "[$0]" where global = true),
          "nullable repl tpl" + tag')?
      h.assert_eq[String](
        null_tpl_exp, consume null_tpl, "nullable repl tpl" + tag')
      let null_tpl_arr =
        _ExpectReplaceBytes(
          h,
          nullable.replace[Array[U8] iso](subj, "[$0]" where global = true),
          "nullable repl tpl arr" + tag')?
      h.assert_array_eq[U8](
        null_tpl_exp.array(), consume null_tpl_arr, "nullable repl tpl arr" +
          tag')
      nullable.dispose()

      let nomatch = Regex("^(a|b)*$", jit)?
      _CheckJit(h, nomatch, jit)
      h.assert_true(
        _ExpectBool(h, nomatch.has_match(a1600), "nomatch control" + tag')?,
        "nomatch control" + tag')
      h.assert_false(
        _ExpectBool(h, nomatch.has_match(bad), "nomatch has_match" + tag')?,
        "nomatch has_match" + tag')
      h.assert_true(nomatch(bad) is RegexNoMatch, "nomatch apply" + tag')
      let no_matches =
        _Iterate(h, nomatch.matches(bad), bad, "nomatch matches" + tag')?
      h.assert_eq[USize](0, no_matches.size(), "nomatch matches" + tag')
      h.assert_array_eq[String](
        [bad],
        _ExpectSplit(h, nomatch.split(bad), "nomatch split" + tag')?,
        "nomatch split" + tag')
      h.assert_true(
        nomatch.replace(bad, "X") is RegexNoMatch, "nomatch replace" + tag')
      h.assert_true(
        nomatch.replace(bad, "X" where global = true) is RegexNoMatch,
        "nomatch global replace" + tag')
      nomatch.dispose()

      let words = Regex("^(\\w+\\s?)*$", jit)?
      _CheckJit(h, words, jit)
      h.assert_true(
        _ExpectBool(h, words.has_match(words_text), "words match" + tag')?,
        "words match" + tag')
      words.dispose()
    end

class \nodoc\ iso _TestWindowsJit is UnitTest
  """
  PCRE2 built for Windows x86/x86-64 has JIT support enabled.
  """
  fun name(): String => "regex/Regex/windows-jit"

  fun apply(h: TestHelper) ? =>
    h.assert_true(_JitAvailable(), "PCRE2 JIT not enabled on Windows")
    let r = Regex("a", true)?
    h.assert_true(r._jit_active(), "JIT not active on Windows")
    r.dispose()

class \nodoc\ iso _TestGlobalReplaceConsistency is UnitTest
  """
  Global `Regex.replace` follows `MatchIterator`'s PCRE2 10.47 step rule
  across all PCRE2 versions and handles backreferences, buffer growth, offsets,
  `Array[U8]`, and error paths. Literal single and global `replace` make no
  extra PCRE2 allocations beyond matching (O(1) across matches), 63-byte
  template expansions fit without retry, and `replace` frees every PCRE2
  allocation on normal, error, and OOM paths.
  """
  fun name(): String => "regex/Regex.replace/global-consistency"

  fun _oracle_replace(r: Regex box, subject: String): String =>
    let it = r.matches(subject)
    if not it.has_next() then
      return "nomatch"
    end
    let out = recover trn String(subject.size()) end
    var copy_from: USize = 0
    for item in it do
      match \exhaustive\ item
      | let m: Match =>
        let start = m.start_pos()
        let finish = m.end_pos_exclusive()
        m.dispose()
        out.append(subject, copy_from, start - copy_from)
        out.append("X")
        copy_from = finish
      | let err: RegexMatchError =>
        return _ErrorTag(err)
      end
    end
    out.append(subject, copy_from, subject.size() - copy_from)
    consume out

  fun _check_case(
    h: TestHelper,
    pattern: String,
    subject: String,
    expected: String,
    jit: Bool,
    options: Array[RegexCompileOption] val = [])
    ?
  =>
    let r = Regex(pattern, jit, options)?
    _CheckJit(h, r, jit)
    let msg: String = pattern + " / " + subject + " jit=" + jit.string()
    let got =
      _ExpectReplace(h, r.replace(subject, "X" where global = true), msg)?
    h.assert_eq[String](expected, consume got, msg)
    r.dispose()

  fun _check_optional_token(
    h: TestHelper,
    pattern: String,
    subject: String,
    replacement: String,
    expected_global: String,
    jit: Bool,
    label': String)
    ?
  =>
    let code = _Compile(pattern, 0)
    h.assert_false(code.is_null(), "probe compile " + label')
    let probe_buf = String(128)
    var probe_len = probe_buf.space()
    let probe_rc =
      @pcre2_substitute_8(
        code,
        subject.cpointer(),
        subject.size(),
        0,
        0,
        Pointer[_Match],
        Pointer[U8],
        replacement.cpointer(),
        replacement.size(),
        probe_buf.cpointer(),
        addressof probe_len)
    @pcre2_code_free_8(code)
    let supported = probe_rc > 0

    let r = Regex(pattern, jit)?
    _CheckJit(h, r, jit)
    if supported then
      probe_buf.truncate(probe_len)
      let got_single =
        _ExpectReplace(
          h, r.replace(subject, replacement), label' + " single")?
      h.assert_eq[String](
        probe_buf.clone(), consume got_single, label' + " single")
      let got =
        _ExpectReplace(
          h, r.replace(subject, replacement where global = true), label')?
      h.assert_eq[String](expected_global, consume got, label')
    else
      h.assert_true(
        r.replace(subject, replacement) is RegexInvalidReplacement,
        label' + " single unsupported")
      h.assert_true(
        r.replace(subject, replacement where global = true) is
          RegexInvalidReplacement,
        label' + " unsupported")
    end
    r.dispose()

  fun apply(h: TestHelper) ? =>
    let anchored: Array[RegexCompileOption] val = [RegexAnchored]
    let end_anchored: Array[RegexCompileOption] val = [RegexEndAnchored]
    let bad_utf8: String =
      String.from_array(recover val [as U8: 0xFF; 0xFE] end)

    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      _check_case(h, "\\Ga*", "baa", "Xbaa", jit)?
      _check_case(h, "\\Gx?", "ab", "Xab", jit)?
      _check_case(h, "(*COMMIT)x?", "ab", "Xab", jit)?
      _check_case(h, "(?:a+(*COMMIT)b)??", "aac", "Xaac", jit)?
      _check_case(h, "a*", "baa", "Xbaa", jit, anchored)?
      _check_case(h, "a*", "ba", "bXX", jit, end_anchored)?
      _check_case(h, "(*CRLF)x*|\\n", "a\r\nb", "XaX\rXXXbX", jit)?

      _check_case(h, "x*", "ab", "XaXbX", jit)?
      _check_case(h, "a*", "baa", "XbXX", jit)?
      _check_case(h, "a*", "a", "XX", jit)?
      _check_case(h, "a*", "", "X", jit)?
      _check_case(h, "a\\K", "aaa", "aXaXaX", jit)?
      _check_case(h, "", "a😀b", "XaX😀XbX", jit)?

      let r_word = Regex("(?<w>[a-z]+)", jit)?
      _CheckJit(h, r_word, jit)
      let expanded =
        _ExpectReplace(
          h,
          r_word.replace("hi yo", "[$1:${w}:$$:$0]" where global = true),
          "backrefs" + tag')?
      h.assert_eq[String](
        "[hi:hi:$:hi] [yo:yo:$:yo]", consume expanded, "backrefs" + tag')
      let emptied =
        _ExpectReplace(
          h,
          r_word.replace("hi yo", "" where global = true),
          "empty repl" + tag')?
      h.assert_eq[String](" ", consume emptied, "empty repl" + tag')

      let s64: String = "a" * 64
      let s70: String = "b" * 70
      let s100: String = "c" * 100
      let s127: String = "d" * 127
      let s130: String = "e" * 130
      let r_lit = Regex("x", jit)?
      _CheckJit(h, r_lit, jit)
      let lit64 =
        _ExpectReplace(
          h, r_lit.replace("x,x", s64 where global = true), "lit64" + tag')?
      h.assert_eq[String](s64 + "," + s64, consume lit64, "lit64" + tag')
      let lit100 =
        _ExpectReplace(
          h, r_lit.replace("x,x", s100 where global = true), "lit100" + tag')?
      h.assert_eq[String](s100 + "," + s100, consume lit100, "lit100" + tag')
      r_lit.dispose()

      let r_cap = Regex("([a-z]+)", jit)?
      _CheckJit(h, r_cap, jit)
      let exp64 =
        _ExpectReplace(
          h, r_cap.replace(s64, "$1" where global = true), "exp64" + tag')?
      h.assert_eq[String](s64, consume exp64, "exp64" + tag')
      let exp_grow =
        _ExpectReplace(
          h,
          r_cap.replace(s70 + "," + s127, "$1" where global = true),
          "exp127" + tag')?
      h.assert_eq[String](s70 + "," + s127, consume exp_grow, "exp127" + tag')
      let exp_grow2 =
        _ExpectReplace(
          h,
          r_cap.replace(s70 + "," + s130, "$1" where global = true),
          "exp130" + tag')?
      h.assert_eq[String](s70 + "," + s130, consume exp_grow2, "exp130" + tag')
      let exp_shrink =
        _ExpectReplace(
          h,
          r_cap.replace(s127 + ",z", "$1" where global = true),
          "shrink" + tag')?
      h.assert_eq[String](s127 + ",z", consume exp_shrink, "shrink" + tag')
      let exp300 =
        _ExpectReplace(
          h,
          r_cap.replace(s100, "$1$1$1" where global = true),
          "exp300" + tag')?
      h.assert_eq[String](s100 + s100 + s100, consume exp300, "exp300" + tag')
      r_cap.dispose()

      let r_shrink0 = Regex("(a*)b", jit)?
      _CheckJit(h, r_shrink0, jit)
      let shrink0 =
        _ExpectReplace(
          h,
          r_shrink0.replace("aaab,b", "$1" where global = true),
          "shrink to empty" + tag')?
      h.assert_eq[String]("aaa,", consume shrink0, "shrink to empty" + tag')
      r_shrink0.dispose()

      // Feature-probed tokens (PCRE2 10.36+ $*MARK, 10.45+ $`, $', $_).
      _check_optional_token(
        h,
        "a(*:M1)|b(*:M2)",
        "ab",
        "$*MARK",
        "M1M2",
        jit,
        "mark" + tag')?
      _check_optional_token(
        h,
        "x",
        "axbxc",
        "[$`:$':$_]",
        "a[a:bxc:axbxc]b[axb:c:axbxc]c",
        jit,
        "subj-tokens" + tag')?

      let r_unset = Regex("a|(b)", jit)?
      _CheckJit(h, r_unset, jit)
      h.assert_true(
        r_unset.replace("a", "$1" where global = true) is
          RegexInvalidReplacement,
        "unset cap 1st" + tag')
      h.assert_true(
        r_unset.replace("ba", "$1" where global = true) is
          RegexInvalidReplacement,
        "unset cap 2nd" + tag')
      r_unset.dispose()

      let subj_arr: Array[U8] val = "hi yo".array()
      let got_arr =
        _ExpectReplaceBytes(
          h,
          r_word.replace[Array[U8] iso](subj_arr, "X" where global = true),
          "array out" + tag')?
      h.assert_array_eq[U8]("X X".array(), consume got_arr, "array out" + tag')
      r_word.dispose()

      let r_a = Regex("a", jit)?
      _CheckJit(h, r_a, jit)
      let off2 =
        _ExpectReplace(
          h,
          r_a.replace("aaa", "X", 2 where global = true),
          "offset 2" + tag')?
      h.assert_eq[String]("aaX", consume off2, "offset 2" + tag')
      h.assert_true(
        r_a.replace("aaa", "X", 4 where global = true) is RegexInvalidOffset,
        "offset 4" + tag')
      h.assert_true(
        r_a.replace("éa", "X", 1 where global = true) is RegexInvalidOffset,
        "mid utf8 offset" + tag')

      h.assert_true(
        r_a.replace("bbb", "X" where global = true) is RegexNoMatch,
        "nomatch" + tag')
      h.assert_true(
        r_a.replace("a" + bad_utf8, "X") is RegexInvalidUtf8,
        "bad subject utf8 tail single" + tag')
      h.assert_true(
        r_a.replace("a" + bad_utf8, "X" where global = true) is
          RegexInvalidUtf8,
        "bad subject utf8 tail" + tag')
      h.assert_true(
        r_a.replace(bad_utf8 + "a", "X" where global = true) is
          RegexInvalidUtf8,
        "bad subject utf8 head" + tag')
      h.assert_true(
        r_a.replace("aaa", bad_utf8 where global = true) is
          RegexInvalidReplacement,
        "bad value utf8" + tag')
      h.assert_true(
        r_a.replace("aaa", "${bad" where global = true) is
          RegexInvalidReplacement,
        "bad $ syntax" + tag')
      r_a.dispose()
      h.assert_true(
        r_a.replace("aaa", "X" where global = true) is RegexDisposed,
        "disposed" + tag')

      let r_astar = Regex("a*", jit)?
      _CheckJit(h, r_astar, jit)
      let off_end =
        _ExpectReplace(
          h,
          r_astar.replace("aaa", "X", 3 where global = true),
          "offset end" + tag')?
      h.assert_eq[String]("aaaX", consume off_end, "offset end" + tag')
      r_astar.dispose()

      // Match error on 2nd match aborts global replace instead of truncating.
      let r_lim = Regex("(*LIMIT_MATCH=10)x|(?:a+)+b", jit)?
      _CheckJit(h, r_lim, jit)
      let lim_subj = "x aaaaaaaaaaaaaaaac"
      let single_ok =
        _ExpectReplace(h, r_lim.replace(lim_subj, "X"), "limit single" + tag')?
      h.assert_eq[String](
        "X aaaaaaaaaaaaaaaac", consume single_ok, "limit single" + tag')
      h.assert_true(
        r_lim.replace(lim_subj, "X" where global = true) is RegexLimitExceeded,
        "limit 2nd match" + tag')
      r_lim.dispose()

      let r_bsk_ok = Regex._create_allow_lookaround_bsk("(?=a\\Kb)a", jit)?
      _CheckJit(h, r_bsk_ok, jit)
      let bsk_out =
        _ExpectReplace(
          h, r_bsk_ok.replace("ab", "X" where global = true), "bsk ok" + tag')?
      h.assert_eq[String]("aXb", consume bsk_out, "bsk ok" + tag')
      r_bsk_ok.dispose()

      let r_bsk_rev = Regex._create_allow_lookaround_bsk("(?=ab\\K)a", jit)?
      _CheckJit(h, r_bsk_rev, jit)
      h.assert_true(
        r_bsk_rev.replace("ab", "X" where global = true) is RegexEngineError,
        "bsk start > end" + tag')
      r_bsk_rev.dispose()

      let r_bsk_rev2 =
        Regex._create_allow_lookaround_bsk("x|(?=ab\\K)a", jit)?
      _CheckJit(h, r_bsk_rev2, jit)
      h.assert_true(
        r_bsk_rev2.replace("xab", "X" where global = true) is RegexEngineError,
        "bsk 2nd start > end" + tag')
      r_bsk_rev2.dispose()

      let r_bsk_lb = Regex._create_allow_lookaround_bsk("(?<=\\Ka)a", jit)?
      _CheckJit(h, r_bsk_lb, jit)
      h.assert_true(
        r_bsk_lb.replace("aaa", "X" where global = true) is RegexEngineError,
        "bsk start < copy_from" + tag')
      r_bsk_lb.dispose()

      let oracle_patterns =
        [ "\\Ga*"; "\\Gx?"; "(*COMMIT)x?"; "(?:a+(*COMMIT)b)??"
          "a*"; "x*"; "a\\K"; "a|b"; ""; "(?=a)" ]
      let oracle_subjects = [""; "a"; "ab"; "baa"; "aac"; "a😀b"]
      for p in oracle_patterns.values() do
        let ro = Regex(p, jit)?
        _CheckJit(h, ro, jit)
        for s in oracle_subjects.values() do
          let expected = _oracle_replace(ro, s)
          let actual: String =
            match \exhaustive\ ro.replace(s, "X" where global = true)
            | let out: String iso => consume out
            | RegexNoMatch => "nomatch"
            | let err: RegexReplaceError => _ErrorTag(err)
            end
          h.assert_eq[String](
            expected, actual, "oracle " + p + " / " + s + tag')
        end
        ro.dispose()
      end
    end

    let alloc_fn =
      @{(size: USize, data: _AllocCounter ref): Pointer[U8] =>
        match data.fail_at
        | let n: USize if data.allocs == n => return Pointer[U8]
        end
        data.allocs = data.allocs + 1
        @malloc(size)
      }
    let free_fn =
      @{(ptr: Pointer[U8], data: _AllocCounter ref) =>
        if not ptr.is_null() then
          data.frees = data.frees + 1
          @free(ptr)
        end
      }
    let stats: _AllocCounter ref = _AllocCounter
    let gctx = @pcre2_general_context_create_8(alloc_fn, free_fn, stats)
    h.assert_false(gctx.is_null(), "general context created")
    let cctx = @pcre2_compile_context_create_8(gctx)
    h.assert_false(cctx.is_null(), "compile context created")

    var alloc_ok = true
    let a63: String = "a" * 63
    let a64: String = "a" * 64
    let a127: String = "a" * 127
    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()
      try
        let ra = Regex._create_with_ccontext(",", jit, cctx)?
        try
          _CheckJit(h, ra, jit)

          stats.reset()
          h.assert_true(
            _ExpectBool(h, ra.has_match("a,b"), "base has_match" + tag')?,
            "base has_match" + tag')
          let base_allocs = stats.allocs
          h.assert_true(base_allocs > 0, "base allocs > 0" + tag')
          h.assert_eq[USize](base_allocs, stats.frees, "base freed" + tag')

          stats.reset()
          let single_lit =
            _ExpectReplace(
              h, ra.replace("a,b", ";"), "alloc single lit" + tag')?
          h.assert_eq[String]("a;b", consume single_lit, "single lit" + tag')
          h.assert_eq[USize](
            base_allocs, stats.allocs, "single lit allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "single lit freed" + tag')

          stats.reset()
          let single_lit_a =
            _ExpectReplaceBytes(
              h,
              ra.replace[Array[U8] iso]("a,b", ";"),
              "alloc single lit arr" + tag')?
          h.assert_array_eq[U8](
            "a;b".array(), consume single_lit_a, "single lit arr" + tag')
          h.assert_eq[USize](
            base_allocs, stats.allocs, "single lit arr allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "single lit arr freed" + tag')

          stats.reset()
          let empty_lit =
            _ExpectReplace(h, ra.replace("a,b", ""), "alloc empty lit" + tag')?
          h.assert_eq[String]("ab", consume empty_lit, "empty lit" + tag')
          h.assert_eq[USize](
            base_allocs, stats.allocs, "empty lit allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "empty lit freed" + tag')

          stats.reset()
          let empty_lit_a =
            _ExpectReplaceBytes(
              h,
              ra.replace[Array[U8] iso]("a,b", ""),
              "alloc empty lit arr" + tag')?
          h.assert_array_eq[U8](
            "ab".array(), consume empty_lit_a, "empty lit arr" + tag')
          h.assert_eq[USize](
            base_allocs, stats.allocs, "empty lit arr allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "empty lit arr freed" + tag')

          stats.reset()
          h.assert_true(
            ra.replace("a,b", bad_utf8) is RegexInvalidReplacement,
            "bad lit repl" + tag')
          h.assert_eq[USize](base_allocs, stats.allocs, "bad lit allocs" + tag')
          h.assert_eq[USize](stats.allocs, stats.frees, "bad lit freed" + tag')

          stats.reset()
          h.assert_true(
            ra.replace[Array[U8] iso]("a,b", bad_utf8) is
              RegexInvalidReplacement,
            "bad lit repl arr" + tag')
          h.assert_eq[USize](
            base_allocs, stats.allocs, "bad lit arr allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "bad lit arr freed" + tag')

          stats.reset()
          let one =
            _ExpectReplace(
              h,
              ra.replace("a,b", ";" where global = true),
              "alloc one" + tag')?
          h.assert_eq[String]("a;b", consume one, "alloc one" + tag')
          let one_allocs = stats.allocs
          h.assert_eq[USize](
            base_allocs, one_allocs, "alloc one == base" + tag')
          h.assert_eq[USize](one_allocs, stats.frees, "alloc one freed" + tag')

          stats.reset()
          let fifty =
            _ExpectReplace(
              h,
              ra.replace("a," * 50, ";" where global = true),
              "alloc fifty" + tag')?
          h.assert_eq[String]("a;" * 50, consume fifty, "alloc fifty" + tag')
          h.assert_eq[USize](
            one_allocs, stats.allocs, "alloc fifty O(1)" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "alloc fifty freed" + tag')

          stats.reset()
          let fifty_a =
            _ExpectReplaceBytes(
              h,
              ra.replace[Array[U8] iso]("a," * 50, ";" where global = true),
              "alloc fifty arr" + tag')?
          h.assert_array_eq[U8](
            ("a;" * 50).array(), consume fifty_a, "alloc fifty arr" + tag')
          h.assert_eq[USize](
            one_allocs, stats.allocs, "alloc fifty arr O(1)" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "alloc fifty arr freed" + tag')

          stats.reset()
          h.assert_true(
            ra.replace("no commas", ";" where global = true) is RegexNoMatch,
            "alloc nomatch" + tag')
          h.assert_eq[USize](stats.allocs, stats.frees, "nomatch freed" + tag')

          stats.reset()
          h.assert_true(
            ra.replace(bad_utf8 + ",", ";" where global = true) is
              RegexInvalidUtf8,
            "alloc bad utf8" + tag')
          h.assert_eq[USize](stats.allocs, stats.frees, "bad utf8 freed" + tag')

          stats.reset()
          h.assert_true(
            ra.replace("a,b", "${bad" where global = true) is
              RegexInvalidReplacement,
            "alloc bad repl" + tag')
          h.assert_eq[USize](stats.allocs, stats.frees, "bad repl freed" + tag')

          stats.reset()
          let single_tpl =
            _ExpectReplace(h, ra.replace("a,b", "[$0]"), "single tpl" + tag')?
          h.assert_eq[String]("a[,]b", consume single_tpl, "single tpl" + tag')
          let single_tpl_allocs = stats.allocs
          // Some PCRE2 builds do not allocate in pcre2_substitute_8.
          let sub_allocates = single_tpl_allocs > base_allocs
          if not sub_allocates then
            h.log("pcre2_substitute_8 did not allocate" + tag')
          end
          h.assert_true(
            single_tpl_allocs >= base_allocs, "single tpl >= base" + tag')
          h.assert_eq[USize](
            single_tpl_allocs, stats.frees, "single tpl freed" + tag')

          stats.reset()
          let single_tpl_a =
            _ExpectReplaceBytes(
              h,
              ra.replace[Array[U8] iso]("a,b", "[$0]"),
              "single tpl arr" + tag')?
          h.assert_array_eq[U8](
            "a[,]b".array(), consume single_tpl_a, "single tpl arr" + tag')
          let single_tpl_a_allocs = stats.allocs
          h.assert_eq[USize](
            single_tpl_allocs, single_tpl_a_allocs, "single tpl arr eq" + tag')
          h.assert_eq[USize](
            single_tpl_a_allocs, stats.frees, "single tpl arr freed" + tag')

          stats.reset()
          let global_tpl =
            _ExpectReplace(
              h,
              ra.replace("a,b,c", "[$0]" where global = true),
              "global tpl" + tag')?
          h.assert_eq[String](
            "a[,]b[,]c", consume global_tpl, "global tpl" + tag')
          let global_tpl_allocs = stats.allocs
          if sub_allocates then
            h.assert_true(
              global_tpl_allocs > single_tpl_allocs,
              "global tpl > single" + tag')
          end
          h.assert_eq[USize](
            global_tpl_allocs, stats.frees, "global tpl freed" + tag')

          stats.reset()
          let global_tpl_a =
            _ExpectReplaceBytes(
              h,
              ra.replace[Array[U8] iso]("a,b,c", "[$0]" where global = true),
              "global tpl arr" + tag')?
          h.assert_array_eq[U8](
            "a[,]b[,]c".array(), consume global_tpl_a, "global tpl arr" + tag')
          h.assert_eq[USize](
            global_tpl_allocs, stats.allocs, "global tpl arr eq" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "global tpl arr freed" + tag')

          var fail_idx: USize = 0
          while fail_idx < one_allocs do
            stats.reset()
            stats.fail_at = fail_idx
            let oom_tag: String = "oom-lit@" + fail_idx.string() + tag'
            h.assert_true(
              ra.replace("a,b", ";" where global = true) is RegexEngineError,
              oom_tag)
            stats.fail_at = None
            h.assert_eq[USize](stats.allocs, stats.frees, oom_tag + " freed")

            stats.reset()
            stats.fail_at = fail_idx
            let oom_tag_a: String = "oom-lit-arr@" + fail_idx.string() + tag'
            h.assert_true(
              ra.replace[Array[U8] iso]("a,b", ";" where global = true) is
                RegexEngineError,
              oom_tag_a)
            stats.fail_at = None
            h.assert_eq[USize](stats.allocs, stats.frees, oom_tag_a + " freed")
            fail_idx = fail_idx + 1
          end

          fail_idx = 0
          while fail_idx < single_tpl_allocs do
            stats.reset()
            stats.fail_at = fail_idx
            let oom_tag: String = "oom-stpl@" + fail_idx.string() + tag'
            h.assert_true(
              ra.replace("a,b", "[$0]") is RegexEngineError, oom_tag)
            stats.fail_at = None
            h.assert_eq[USize](stats.allocs, stats.frees, oom_tag + " freed")

            stats.reset()
            stats.fail_at = fail_idx
            let oom_tag_a: String = "oom-stpl-arr@" + fail_idx.string() + tag'
            h.assert_true(
              ra.replace[Array[U8] iso]("a,b", "[$0]") is RegexEngineError,
              oom_tag_a)
            stats.fail_at = None
            h.assert_eq[USize](stats.allocs, stats.frees, oom_tag_a + " freed")
            fail_idx = fail_idx + 1
          end

          fail_idx = 0
          while fail_idx < global_tpl_allocs do
            stats.reset()
            stats.fail_at = fail_idx
            let oom_tag: String = "oom-gtpl@" + fail_idx.string() + tag'
            h.assert_true(
              ra.replace("a,b,c", "[$0]" where global = true) is
                RegexEngineError,
              oom_tag)
            stats.fail_at = None
            h.assert_eq[USize](stats.allocs, stats.frees, oom_tag + " freed")

            stats.reset()
            stats.fail_at = fail_idx
            let oom_tag_a: String = "oom-gtpl-arr@" + fail_idx.string() + tag'
            h.assert_true(
              ra.replace[Array[U8] iso]("a,b,c", "[$0]" where global = true) is
                RegexEngineError,
              oom_tag_a)
            stats.fail_at = None
            h.assert_eq[USize](stats.allocs, stats.frees, oom_tag_a + " freed")
            fail_idx = fail_idx + 1
          end

          let ra_plus = Regex._create_with_ccontext("a+", jit, cctx)?
          try
            _CheckJit(h, ra_plus, jit)

            stats.reset()
            let plus_small =
              _ExpectReplace(
                h, ra_plus.replace("a", "$0"), "plus small" + tag')?
            h.assert_eq[String]("a", consume plus_small, "plus small" + tag')
            let plus_small_allocs = stats.allocs
            h.assert_eq[USize](
              plus_small_allocs, stats.frees, "plus small freed" + tag')

            stats.reset()
            let plus_63 =
              _ExpectReplace(h, ra_plus.replace(a63, "$0"), "plus 63" + tag')?
            h.assert_eq[String](a63, consume plus_63, "plus 63" + tag')
            h.assert_eq[USize](
              plus_small_allocs, stats.allocs, "plus 63 no retry" + tag')
            h.assert_eq[USize](
              stats.allocs, stats.frees, "plus 63 freed" + tag')

            stats.reset()
            let plus_63_a =
              _ExpectReplaceBytes(
                h,
                ra_plus.replace[Array[U8] iso](a63, "$0"),
                "plus 63 arr" + tag')?
            h.assert_array_eq[U8](
              a63.array(), consume plus_63_a, "plus 63 arr" + tag')
            h.assert_eq[USize](
              plus_small_allocs, stats.allocs, "plus 63 arr no retry" + tag')
            h.assert_eq[USize](
              stats.allocs, stats.frees, "plus 63 arr freed" + tag')

            stats.reset()
            let plus_ov =
              _ExpectReplace(h, ra_plus.replace(a64, "$0"), "plus 64" + tag')?
            h.assert_eq[String](a64, consume plus_ov, "plus 64" + tag')
            let plus_ov_allocs = stats.allocs
            if sub_allocates then
              h.assert_true(
                plus_ov_allocs > plus_small_allocs, "plus 64 retried" + tag')
            end
            h.assert_eq[USize](
              plus_ov_allocs, stats.frees, "plus 64 freed" + tag')

            stats.reset()
            let plus_ov_a =
              _ExpectReplaceBytes(
                h,
                ra_plus.replace[Array[U8] iso](a64, "$0"),
                "plus 64 arr" + tag')?
            h.assert_array_eq[U8](
              a64.array(), consume plus_ov_a, "plus 64 arr" + tag')
            let plus_ov_a_allocs = stats.allocs
            h.assert_eq[USize](
              plus_ov_allocs, plus_ov_a_allocs, "plus 64 arr eq" + tag')
            h.assert_eq[USize](
              plus_ov_a_allocs, stats.frees, "plus 64 arr freed" + tag')

            stats.reset()
            let plus_127 =
              _ExpectReplace(h, ra_plus.replace(a127, "$0"), "plus 127" + tag')?
            h.assert_eq[String](a127, consume plus_127, "plus 127" + tag')
            h.assert_eq[USize](
              plus_ov_allocs, stats.allocs, "plus 127 single retry" + tag')
            h.assert_eq[USize](
              stats.allocs, stats.frees, "plus 127 freed" + tag')

            stats.reset()
            let plus_127_a =
              _ExpectReplaceBytes(
                h,
                ra_plus.replace[Array[U8] iso](a127, "$0"),
                "plus 127 arr" + tag')?
            h.assert_array_eq[U8](
              a127.array(), consume plus_127_a, "plus 127 arr" + tag')
            h.assert_eq[USize](
              plus_ov_allocs, stats.allocs, "plus 127 arr single retry" + tag')
            h.assert_eq[USize](
              stats.allocs, stats.frees, "plus 127 arr freed" + tag')

            let tpl100: String = ("x" * 98) + "$0"
            let exp100: String = ("x" * 98) + "aa"
            stats.reset()
            let long_tpl =
              _ExpectReplace(
                h, ra_plus.replace("aa", tpl100), "long tpl 100" + tag')?
            h.assert_eq[String](exp100, consume long_tpl, "long tpl 100" + tag')
            h.assert_eq[USize](
              plus_small_allocs, stats.allocs, "long tpl 100 no retry" + tag')
            h.assert_eq[USize](
              stats.allocs, stats.frees, "long tpl 100 freed" + tag')

            stats.reset()
            let long_tpl_a =
              _ExpectReplaceBytes(
                h,
                ra_plus.replace[Array[U8] iso]("aa", tpl100),
                "long tpl 100 arr" + tag')?
            h.assert_array_eq[U8](
              exp100.array(), consume long_tpl_a, "long tpl 100 arr" + tag')
            h.assert_eq[USize](
              plus_small_allocs,
              stats.allocs,
              "long tpl 100 arr no retry" + tag')
            h.assert_eq[USize](
              stats.allocs, stats.frees, "long tpl 100 arr freed" + tag')

            let exp101: String = ("x" * 98) + "aaa"
            stats.reset()
            let long_tpl_ov =
              _ExpectReplace(
                h, ra_plus.replace("aaa", tpl100), "long tpl 101" + tag')?
            h.assert_eq[String](
              exp101, consume long_tpl_ov, "long tpl 101" + tag')
            if sub_allocates then
              h.assert_true(
                stats.allocs > plus_small_allocs,
                "long tpl 101 retried" + tag')
            end
            h.assert_eq[USize](
              stats.allocs, stats.frees, "long tpl 101 freed" + tag')

            stats.reset()
            let long_tpl_ov_a =
              _ExpectReplaceBytes(
                h,
                ra_plus.replace[Array[U8] iso]("aaa", tpl100),
                "long tpl 101 arr" + tag')?
            h.assert_array_eq[U8](
              exp101.array(), consume long_tpl_ov_a, "long tpl 101 arr" + tag')
            if sub_allocates then
              h.assert_true(
                stats.allocs > plus_small_allocs,
                "long tpl 101 arr retried" + tag')
            end
            h.assert_eq[USize](
              stats.allocs, stats.frees, "long tpl 101 arr freed" + tag')

            var ov_fail: USize = 0
            while ov_fail < plus_ov_allocs do
              stats.reset()
              stats.fail_at = ov_fail
              let oom_tag: String = "oom-ov@" + ov_fail.string() + tag'
              h.assert_true(
                ra_plus.replace(a64, "$0") is RegexEngineError, oom_tag)
              stats.fail_at = None
              h.assert_eq[USize](stats.allocs, stats.frees, oom_tag + " freed")

              stats.reset()
              stats.fail_at = ov_fail
              let oom_tag_a: String = "oom-ov-arr@" + ov_fail.string() + tag'
              h.assert_true(
                ra_plus.replace[Array[U8] iso](a64, "$0") is RegexEngineError,
                oom_tag_a)
              stats.fail_at = None
              h.assert_eq[USize](
                stats.allocs, stats.frees, oom_tag_a + " freed")
              ov_fail = ov_fail + 1
            end
          else
            alloc_ok = false
          then
            ra_plus.dispose()
          end
        else
          alloc_ok = false
        then
          ra.dispose()
        end
      else
        alloc_ok = false
      end
    end

    @pcre2_compile_context_free_8(cctx)
    @pcre2_general_context_free_8(gctx)
    if not alloc_ok then
      error
    end

class \nodoc\ iso _TestRegexEscape is UnitTest
  fun name(): String => "regex/RegexEscape"

  fun apply(h: TestHelper) ? =>
    let payloads: Array[String] val =
      [ "secret\\E|.*"
        "\\Qliteral\\E|.*"
        "(*ACCEPT)"
        "\\C"
        "(a+)+$"
        "(?x) a # comment\n b"
        "[a-z]{1,3}^$.*+?()|\\" ]
    for payload in payloads.values() do
      let escaped = RegexEscape.pattern(payload)
      h.assert_false(escaped.contains("\0"), "no raw NUL: " + payload)
      h.assert_true(_ValidUtf8(escaped), "valid UTF-8: " + payload)

      let r_opt =
        Regex(escaped where options = [RegexAnchored; RegexEndAnchored])?
      h.assert_true(
        _ExpectBool(h, r_opt.has_match(payload), payload)?,
        "anchored match: " + payload)
      h.assert_false(
        _ExpectBool(h, r_opt.has_match("anything"), payload)?,
        "anchored reject anything")
      h.assert_false(
        _ExpectBool(h, r_opt.has_match(payload + "\n"), payload)?,
        "anchored reject newline")
      r_opt.dispose()

      for jit in [true; false].values() do
        let r = Regex("\\A" + escaped + "\\z", jit)?
        _CheckJit(h, r, jit)
        h.assert_true(
          _ExpectBool(h, r.has_match(payload), payload)?,
          "jit match: " + payload)
        h.assert_false(
          _ExpectBool(h, r.has_match("anything"), payload)?,
          "jit reject anything")
        h.assert_false(
          _ExpectBool(h, r.has_match(payload + "\n"), payload)?,
          "jit reject newline")
        r.dispose()
      end
    end

    let modes: Array[String] val =
      [ ""
        "(?x)"
        "(?xx)"
        "(*UCP)"
        "(*UCP)(?x)"
        "(*UCP)(?xx)" ]
    var code: U8 = 0
    while code < 128 do
      let subj = String.from_array(recover val [code] end)
      let other =
        String.from_array(
          recover val [if code == 'x' then 'y' else 'x' end] end)
      let escaped = RegexEscape.pattern(subj)
      h.assert_false(escaped.contains("\0"), "ASCII no raw NUL")

      for mode in modes.values() do
        let r_opt =
          Regex(
            mode + escaped
            where options = [RegexAnchored; RegexEndAnchored])?
        h.assert_true(
          _ExpectBool(h, r_opt.has_match(subj), mode)?,
          "ASCII opt match " + code.string() + " " + mode)
        h.assert_false(
          _ExpectBool(h, r_opt.has_match(other), mode)?,
          "ASCII opt reject " + code.string() + " " + mode)
        r_opt.dispose()

        for jit in [true; false].values() do
          let r = Regex(mode + "\\A" + escaped + "\\z", jit)?
          _CheckJit(h, r, jit)
          h.assert_true(
            _ExpectBool(h, r.has_match(subj), mode)?,
            "ASCII jit match " + code.string() + " " + mode)
          h.assert_false(
            _ExpectBool(h, r.has_match(other), mode)?,
            "ASCII jit reject " + code.string() + " " + mode)
          r.dispose()
        end
      end
      code = code + 1
    end

    let nul_cases: Array[(String, String)] val =
      [ ("a\0b", "ab")
        ("\0", "x")
        ("\00", "\0")
        ("\0a", "\x0a")
        ("\0F", "\x0f")
        ("\0{", "\0x") ]
    let has_nul_verb =
      try
        let probe = Regex("(*NUL)a")?
        probe.dispose()
        true
      else
        false
      end
    for (s, bad) in nul_cases.values() do
      let escaped = RegexEscape.pattern(s)
      h.assert_false(escaped.contains("\0"), "NUL case must not hold raw NUL")
      for jit in [true; false].values() do
        for mode in [""; "(?x)"].values() do
          let r = Regex(mode + "\\A" + escaped + "\\z", jit)?
          _CheckJit(h, r, jit)
          h.assert_true(_ExpectBool(h, r.has_match(s), "NUL")?, "NUL match")
          h.assert_false(_ExpectBool(h, r.has_match(bad), "NUL")?, "NUL reject")
          r.dispose()
        end
        if has_nul_verb then
          let rn = Regex("(*NUL)(?x)\\A" + escaped + "\\z", jit)?
          _CheckJit(h, rn, jit)
          h.assert_true(
            _ExpectBool(h, rn.has_match(s), "(*NUL)")?, "(*NUL) match")
          h.assert_false(
            _ExpectBool(h, rn.has_match(bad), "(*NUL)")?, "(*NUL) reject")
          rn.dispose()
        end
      end
    end

    // Unicode code points including (?x) Unicode whitespace, combining mark,
    // and UTF-8 lead-byte range boundaries.
    let unicode_cases: Array[String] val =
      [ "\u0080"
        "\u0085"
        "\u00E9"
        "\u07FF"
        "\u0800"
        "\u200E"
        "\u200F"
        "\u2028"
        "\u2029"
        "\u20AC"
        "\uD7FF"
        "\uE000"
        "\uFFFD"
        "\uFFFF"
        "\U010000"
        "\U01F600"
        "\U10FFFF"
        "e\u0301" ]
    for u in unicode_cases.values() do
      let escaped = RegexEscape.pattern(u)
      h.assert_true(_ValidUtf8(escaped), "Unicode valid UTF-8")
      for mode in modes.values() do
        let r_opt =
          Regex(
            mode + escaped
            where options = [RegexAnchored; RegexEndAnchored])?
        h.assert_true(
          _ExpectBool(h, r_opt.has_match(u), mode)?,
          "Unicode opt match " + mode)
        h.assert_false(
          _ExpectBool(h, r_opt.has_match("x"), mode)?,
          "Unicode opt reject x " + mode)
        r_opt.dispose()

        for jit in [true; false].values() do
          let r = Regex(mode + "\\A" + escaped + "\\z", jit)?
          _CheckJit(h, r, jit)
          h.assert_true(
            _ExpectBool(h, r.has_match(u), mode)?, "Unicode match " + mode)
          h.assert_false(
            _ExpectBool(h, r.has_match("x"), mode)?, "Unicode reject x " + mode)
          r.dispose()
        end
      end
      let r_ci =
        Regex(
          escaped
          where options = [RegexCaseless; RegexAnchored; RegexEndAnchored])?
      h.assert_true(
        _ExpectBool(h, r_ci.has_match(u), "ci")?, "Unicode caseless match")
      h.assert_false(
        _ExpectBool(h, r_ci.has_match("x"), "ci")?, "Unicode caseless reject x")
      r_ci.dispose()
    end

    let r_ucase =
      Regex(
        RegexEscape.pattern("\u00E9")
        where options = [RegexCaseless; RegexAnchored; RegexEndAnchored])?
    h.assert_true(
      _ExpectBool(h, r_ucase.has_match("\u00C9"), "ucase")?,
      "Unicode caseless folds e-acute")
    h.assert_false(
      _ExpectBool(h, r_ucase.has_match("e"), "ucase")?,
      "Unicode caseless rejects plain e")
    r_ucase.dispose()

    for jit in [true; false].values() do
      let r_ucase_jit =
        Regex(
          "\\A" + RegexEscape.pattern("\u00E9") + "\\z",
          jit
          where options = [RegexCaseless])?
      _CheckJit(h, r_ucase_jit, jit)
      h.assert_true(
        _ExpectBool(h, r_ucase_jit.has_match("\u00C9"), "ucase jit")?,
        "Unicode caseless jit match")
      h.assert_false(
        _ExpectBool(h, r_ucase_jit.has_match("e"), "ucase jit")?,
        "Unicode caseless jit reject")
      r_ucase_jit.dispose()

      let r_ls =
        Regex("(?x)\\Aa" + RegexEscape.pattern("\u2028") + "b\\z", jit)?
      _CheckJit(h, r_ls, jit)
      h.assert_true(
        _ExpectBool(h, r_ls.has_match("a\u2028b"), "ls")?,
        "(?x) U+2028 matches literal")
      h.assert_false(
        _ExpectBool(h, r_ls.has_match("ab"), "ls")?,
        "(?x) U+2028 must not skip U+2028")
      r_ls.dispose()
    end

    let invalid_cases: Array[Array[U8] val] val =
      [ recover val [0x80] end
        recover val [0xBF] end
        recover val [0xC0] end
        recover val [0xC1] end
        recover val [0xC2] end
        recover val [0xC0; 0xAF] end
        recover val [0xE2; 0x80] end
        recover val [0xE0; 0x80; 0xAF] end
        recover val [0xED; 0xA0; 0x80] end
        recover val [0xED; 0xBF; 0xBF] end
        recover val [0xF0; 0x9F; 0x98] end
        recover val [0xF0; 0x80; 0x80; 0xAF] end
        recover val [0xF4; 0x90; 0x80; 0x80] end
        recover val [0xF5] end
        recover val [0xFF] end
        recover val [0xC3; 'a'; 0xA9] end ]
    for bad in invalid_cases.values() do
      let escaped = RegexEscape.pattern(bad)
      h.assert_false(_ValidUtf8(escaped), "invalid UTF-8 stayed invalid")
      h.assert_error({() ? => Regex(escaped)? }, "Regex rejects invalid UTF-8")
      let with_prefix: String = "a" + escaped
      h.assert_error({() ? => Regex(with_prefix)? }, "prefix + invalid")
      let with_suffix: String = escaped + "a"
      h.assert_error({() ? => Regex(with_suffix)? }, "invalid + suffix")
      let with_unicode: String = escaped + "\u00E9"
      h.assert_error({() ? => Regex(with_unicode)? }, "invalid + unicode")
    end

    let split_pairs: Array[(Array[U8] val, Array[U8] val)] val =
      [ (recover val [0xC3] end, recover val [0xA9] end)
        (recover val [0xE2] end, recover val [0x80; 0xA8] end)
        (recover val [0xE2; 0x80] end, recover val [0xA8] end)
        (recover val [0xF0; 0x9F] end, recover val [0x98; 0x80] end) ]
    for (left, right) in split_pairs.values() do
      let fused: String = RegexEscape.pattern(left) + RegexEscape.pattern(right)
      h.assert_false(_ValidUtf8(fused), "split halves must not fuse")
      h.assert_error({() ? => Regex(fused)? }, "Regex rejects split halves")
    end

    let empty_esc = RegexEscape.pattern("")
    h.assert_eq[String]("", empty_esc, "empty input returns empty string")
    let r_empty_opt =
      Regex(empty_esc where options = [RegexAnchored; RegexEndAnchored])?
    h.assert_true(
      _ExpectBool(h, r_empty_opt.has_match(""), "empty opt")?,
      "empty opt matches empty")
    h.assert_false(
      _ExpectBool(h, r_empty_opt.has_match("a"), "empty opt")?,
      "empty opt rejects a")
    r_empty_opt.dispose()
    for jit in [true; false].values() do
      let r_empty = Regex("\\A" + empty_esc + "\\z", jit)?
      _CheckJit(h, r_empty, jit)
      h.assert_true(
        _ExpectBool(h, r_empty.has_match(""), "empty jit")?,
        "empty jit matches empty")
      h.assert_false(
        _ExpectBool(h, r_empty.has_match("a"), "empty jit")?,
        "empty jit rejects a")
      r_empty.dispose()
    end

    let s_val: String = "a.b\0\u00E9"
    let s_ref = String .> append(s_val)
    let a_val: Array[U8] val = s_val.array()
    let a_ref = Array[U8] .> append(a_val)
    let e_val = RegexEscape.pattern(s_val)
    h.assert_eq[String](e_val, RegexEscape.pattern(s_ref), "String ref")
    h.assert_eq[String](e_val, RegexEscape.pattern(a_val), "Array[U8] val")
    h.assert_eq[String](e_val, RegexEscape.pattern(a_ref), "Array[U8] ref")

    let all_opts_lit = RegexEscape.pattern("^Hello.World$\nLine2")
    let r_all_opts =
      Regex(
        all_opts_lit
        where options =
          [ RegexCaseless
            RegexMultiline
            RegexDotAll
            RegexAnchored
            RegexEndAnchored ])?
    h.assert_true(
      _ExpectBool(h, r_all_opts.has_match("^hello.world$\nline2"), "all")?,
      "all options match")
    h.assert_false(
      _ExpectBool(h, r_all_opts.has_match("hello.world\nline2"), "all")?,
      "all options anchors")
    h.assert_false(
      _ExpectBool(h, r_all_opts.has_match("^helloXworld$\nline2"), "all")?,
      "all options dot")
    r_all_opts.dispose()

    for jit in [true; false].values() do
      let r_opts_jit =
        Regex(
          "\\A" + all_opts_lit + "\\z",
          jit
          where options = [RegexCaseless; RegexMultiline; RegexDotAll])?
      _CheckJit(h, r_opts_jit, jit)
      h.assert_true(
        _ExpectBool(h, r_opts_jit.has_match("^hello.world$\nline2"), "opts")?,
        "opts jit match")
      h.assert_false(
        _ExpectBool(h, r_opts_jit.has_match("hello.world\nline2"), "opts")?,
        "opts jit anchors")
      h.assert_false(
        _ExpectBool(h, r_opts_jit.has_match("^helloXworld$\nline2"), "opts")?,
        "opts jit dot")
      r_opts_jit.dispose()
    end

    let r_pref = Regex("\\A" + RegexEscape.pattern("foo.bar:") + "\\d+\\z")?
    h.assert_true(
      _ExpectBool(h, r_pref.has_match("foo.bar:42"), "pref")?,
      "prefix+digits match")
    h.assert_false(
      _ExpectBool(h, r_pref.has_match("fooXbar:42"), "pref")?,
      "prefix+digits literal dot")
    r_pref.dispose()

    let alts = [RegexEscape.pattern("a+b"); RegexEscape.pattern("c*d")]
    let r_alt =
      Regex(
        "|".join(alts.values())
        where options = [RegexAnchored; RegexEndAnchored])?
    h.assert_true(_ExpectBool(h, r_alt.has_match("a+b"), "alt 1")?, "alt 1")
    h.assert_true(_ExpectBool(h, r_alt.has_match("c*d"), "alt 2")?, "alt 2")
    h.assert_false(
      _ExpectBool(h, r_alt.has_match("aaab"), "alt +")?, "alt literal +")
    r_alt.dispose()

    let r_quant =
      Regex(
        "(?:" + RegexEscape.pattern("a.b") + ")+"
        where options = [RegexAnchored; RegexEndAnchored])?
    h.assert_true(
      _ExpectBool(h, r_quant.has_match("a.ba.b"), "quant")?,
      "grouped quantifier")
    h.assert_false(
      _ExpectBool(h, r_quant.has_match("a.bb"), "quant")?,
      "grouped quantifier rejects a.bb")
    r_quant.dispose()

    let r_backref = Regex("\\A(a)\\g{1}" + RegexEscape.pattern("0") + "\\z")?
    h.assert_true(
      _ExpectBool(h, r_backref.has_match("aa0"), "backref")?,
      "\\g{1} + escaped digit")
    h.assert_false(
      _ExpectBool(h, r_backref.has_match("a\x08"), "backref")?,
      "\\g{1} does not form \\10")
    r_backref.dispose()

    let r_trail_bs = Regex("\\A" + RegexEscape.pattern("a\\") + "$")?
    h.assert_true(
      _ExpectBool(h, r_trail_bs.has_match("a\\"), "trail bs")?,
      "trailing backslash matches a\\")
    h.assert_false(
      _ExpectBool(h, r_trail_bs.has_match("a$"), "trail bs")?,
      "trailing backslash rejects a$")
    h.assert_false(
      _ExpectBool(h, r_trail_bs.has_match("a\\$"), "trail bs")?,
      "trailing backslash rejects a\\$")
    r_trail_bs.dispose()

primitive \nodoc\ _UnicodeScalarGen
  fun apply(): Generator[String] =>
    let cp_gen =
      Generators.frequency[U32](
        [ (2, Generators.u32(0x0080, 0x07FF))
          (2, Generators.u32(0x0800, 0xD7FF))
          (2, Generators.u32(0xE000, 0xFFFF))
          (2, Generators.u32(0x10000, 0x10FFFF)) ])
    cp_gen.map[String]({(cp: U32): String =>
      let buf = recover String(4) end
      buf.push_utf32(cp)
      consume buf
    })

class \nodoc\ iso _TestRegexEscapeRoundTripProp is Property[String]
  fun name(): String => "regex/RegexEscape/round_trip"

  fun gen(): Generator[String] =>
    let specials: Array[String] val =
      [ "."; "*"; "+"; "?"; "\\"; "\\E"; "\\Q"; "\\C"
        "("; ")"; "["; "]"; "{"; "}"; "^"; "$"; "|"
        "#"; " "; "\t"; "\n"; "\r"; "\0"; "_"; "-"; ":"
        "\u0085"; "\u200E"; "\u200F"; "\u2028"; "\u2029"
        "\u00E9"; "\u20AC"; "\U01F600"; "e\u0301" ]
    let alnums: Array[String] val =
      [ "a"; "z"; "A"; "Z"; "0"; "9"; "x"; "y" ]
    let ascii_gen =
      Generators.u8(0, 127).map[String]({(b: U8): String =>
        String.from_array(recover val [b] end)
      })
    let chunk_gen =
      Generators.frequency[String](
        [ (5, Generators.one_of[String](specials))
          (3, Generators.one_of[String](alnums))
          (2, ascii_gen)
          (3, _UnicodeScalarGen()) ])
    Generators.array_of[String](chunk_gen where from = 0, to = 16)
      .map[String]({(parts: Array[String]): String =>
        let out = recover String end
        for p in parts.values() do
          out.append(p)
        end
        consume out
      })

  fun ref property(s: String, h: PropertyHelper) ? =>
    let escaped = RegexEscape.pattern(s)
    h.assert_false(escaped.contains("\0"), "escaped contains raw NUL")
    h.assert_true(_ValidUtf8(escaped), "escaped is not valid UTF-8")

    let longer: String = s + "x"
    let mutations = Array[String]
    let runes = Array[U32]
    for cp in s.runes() do
      runes.push(cp)
    end
    if runes.size() > 0 then
      var idx: USize = 0
      while idx < runes.size() do
        let buf = recover String(s.size()) end
        var j: USize = 0
        while j < runes.size() do
          let cp = runes(j)?
          if j == idx then
            buf.push(if cp == 'x' then 'y' else 'x' end)
          else
            buf.push_utf32(cp)
          end
          j = j + 1
        end
        mutations.push(consume buf)
        idx = idx + 1
      end
    else
      mutations.push("x")
    end

    let modes: Array[String] val = [""; "(?x)"; "(?xx)"; "(*UCP)"]
    for mode in modes.values() do
      let r_opt =
        Regex(mode + escaped where options = [RegexAnchored; RegexEndAnchored])?
      h.assert_true(
        _ExpectBool(h, r_opt.has_match(s), mode)?,
        "opt match failed in " + mode)
      h.assert_false(
        _ExpectBool(h, r_opt.has_match(longer), mode)?,
        "opt matched longer in " + mode)
      for mutated in mutations.values() do
        h.assert_false(
          _ExpectBool(h, r_opt.has_match(mutated), mode)?,
          "opt matched mutated in " + mode)
      end
      r_opt.dispose()

      for jit in [true; false].values() do
        let r = Regex(mode + "\\A" + escaped + "\\z", jit)?
        _CheckJit(h, r, jit)
        h.assert_true(
          _ExpectBool(h, r.has_match(s), mode)?, "jit match failed in " + mode)
        h.assert_false(
          _ExpectBool(h, r.has_match(longer), mode)?,
          "jit matched longer in " + mode)
        for mutated in mutations.values() do
          h.assert_false(
            _ExpectBool(h, r.has_match(mutated), mode)?,
            "jit matched mutated in " + mode)
        end
        r.dispose()
      end
    end

class \nodoc\ iso _TestRegexEscapeUtf8ValidityProp
  is Property[(Array[U8] val, Array[U8] val)]
  fun name(): String => "regex/RegexEscape/utf8_validity"

  fun gen(): Generator[(Array[U8] val, Array[U8] val)] =>
    let raw_byte_gen =
      Generators.frequency[U8](
        [ (1, Generators.unit[U8](0))
          (3, Generators.u8(1, 0x7F))
          (4, Generators.u8(0x80, 0xBF))
          (2, Generators.u8(0xC2, 0xDF))
          (2, Generators.u8(0xE0, 0xEF))
          (2, Generators.u8(0xF0, 0xF4))
          (2, Generators.one_of[U8]([0xC0; 0xC1]))
          (2, Generators.u8(0xF5, 0xFF)) ])
    let raw_bytes_gen =
      Generators.array_of[U8](raw_byte_gen where from = 0, to = 12)
        .map[Array[U8] val]({(arr: Array[U8]): Array[U8] val => arr.clone() })
    let valid_chunk_gen =
      Generators.frequency[String](
        [ (2, Generators.u8(0, 127).map[String]({(b: U8): String =>
            String.from_array(recover val [b] end)
          }))
          (4, _UnicodeScalarGen()) ])
    let valid_bytes_gen =
      Generators.array_of[String](valid_chunk_gen where from = 0, to = 6)
        .map[Array[U8] val]({(parts: Array[String]): Array[U8] val =>
          let out = recover String end
          for p in parts.values() do
            out.append(p)
          end
          let s: String = consume out
          s.array()
        })
    let invalid_samples: Array[Array[U8] val] val =
      [ recover val [0x80] end
        recover val [0xC0; 0xAF] end
        recover val [0xC3] end
        recover val [0xE0; 0x80; 0xAF] end
        recover val [0xED; 0xA0; 0x80] end
        recover val [0xF0; 0x80; 0x80; 0xAF] end
        recover val [0xF4; 0x90; 0x80; 0x80] end
        recover val [0xF5] end ]
    let one_side_gen =
      Generators.frequency[Array[U8] val](
        [ (3, valid_bytes_gen)
          (3, raw_bytes_gen)
          (2, Generators.one_of[Array[U8] val](invalid_samples)) ])
    let split_pair_gen =
      Generators.zip2[String, USize](
        _UnicodeScalarGen(), Generators.usize(1, 3))
        .map[(Array[U8] val, Array[U8] val)](
          {(arg: (String, USize)): (Array[U8] val, Array[U8] val) =>
            (let s, let raw_cut) = arg
            let cut = raw_cut.min(s.size() - 1).max(1)
            let bytes = s.array()
            let left: Array[U8] val = recover val bytes.slice(0, cut) end
            let right: Array[U8] val = recover val bytes.slice(cut) end
            (left, right)
          })
    Generators.frequency[(Array[U8] val, Array[U8] val)](
      [ (4, Generators.zip2[Array[U8] val, Array[U8] val](
          one_side_gen, one_side_gen))
        (3, split_pair_gen) ])

  fun ref property(arg1: (Array[U8] val, Array[U8] val), h: PropertyHelper) ? =>
    (let a, let b) = arg1
    let va = _ValidUtf8(String.from_array(a))
    let vb = _ValidUtf8(String.from_array(b))
    let ea = RegexEscape.pattern(a)
    let eb = RegexEscape.pattern(b)

    h.assert_false(ea.contains("\0"), "ea contains raw NUL")
    h.assert_false(eb.contains("\0"), "eb contains raw NUL")
    h.assert_eq[Bool](va, _ValidUtf8(ea), "UTF-8 validity changed for a")
    h.assert_eq[Bool](vb, _ValidUtf8(eb), "UTF-8 validity changed for b")

    let joined: String = ea + eb
    h.assert_eq[Bool](
      va and vb, _ValidUtf8(joined), "concatenation changed UTF-8 validity")

    if not va then
      h.assert_error({() ? => Regex(ea)? }, "Regex compiled invalid ea")
    end
    if not vb then
      h.assert_error({() ? => Regex(eb)? }, "Regex compiled invalid eb")
    end
    if va and vb then
      let r = Regex(joined)?
      r.dispose()
    else
      h.assert_error(
        {() ? => Regex(joined)? }, "Regex compiled invalid ea + eb")
    end

class \nodoc\ iso _TestMatchDispose is UnitTest
  """
  After `Match.dispose()` or `Regex.dispose()`, a `Match` from `Regex.apply` or
  `MatchIterator.next()` keeps its size and position values, raises an error
  from `apply` and `find`, and returns an empty array from `groups()`.
  """
  fun name(): String => "regex/Match/dispose"

  fun _check_live(h: TestHelper, m: Match box, ctx: String) ? =>
    h.assert_eq[U32](3, m.size(), ctx + " live size")
    h.assert_eq[USize](1, m.start_pos(), ctx + " live start")
    h.assert_eq[USize](3, m.end_pos(), ctx + " live end")
    h.assert_eq[USize](4, m.end_pos_exclusive(), ctx + " live end_excl")
    h.assert_eq[String]("aaa", m(0)?, ctx + " live m(0)")
    h.assert_eq[String]("aaa", m(1)?, ctx + " live m(1)")
    h.assert_eq[String]("aaa", m.find("n")?, ctx + " live find")
    h.assert_array_eq[String](["aaa"; ""], m.groups(), ctx + " live groups")

  fun _check_unavailable(h: TestHelper, m: Match box, ctx: String) =>
    h.assert_eq[U32](3, m.size(), ctx + " size")
    h.assert_eq[USize](1, m.start_pos(), ctx + " start")
    h.assert_eq[USize](3, m.end_pos(), ctx + " end")
    h.assert_eq[USize](4, m.end_pos_exclusive(), ctx + " end_excl")
    h.assert_error({() ? => m(0)? }, ctx + " m(0)")
    h.assert_error({() ? => m(1)? }, ctx + " m(1)")
    h.assert_error({() ? => m.find("n")? }, ctx + " find")
    h.assert_array_eq[String](Array[String], m.groups(), ctx + " groups")

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      let r1 = Regex("(?<n>a+)(b)?", jit)?
      _CheckJit(h, r1, jit)
      let ma1 = _ExpectMatch(h, r1("xaaa"), "ma1" + tag')?
      _check_live(h, ma1, "apply match-dispose" + tag')?
      ma1.dispose()
      h.assert_true(ma1._disposed(), "apply match disposed" + tag')
      _check_unavailable(h, ma1, "apply match-dispose" + tag')

      let mi1 =
        _ExpectIterMatch(h, r1.matches("xaaa").next()?, "mi1" + tag')?
      _check_live(h, mi1, "iter match-dispose" + tag')?
      mi1.dispose()
      h.assert_true(mi1._disposed(), "iter match disposed" + tag')
      _check_unavailable(h, mi1, "iter match-dispose" + tag')
      r1.dispose()

      let r2 = Regex("(?<n>a+)(b)?", jit)?
      _CheckJit(h, r2, jit)
      let ma2 = _ExpectMatch(h, r2("xaaa"), "ma2" + tag')?
      let mi2 =
        _ExpectIterMatch(h, r2.matches("xaaa").next()?, "mi2" + tag')?
      _check_live(h, ma2, "apply regex-dispose" + tag')?
      _check_live(h, mi2, "iter regex-dispose" + tag')?
      r2.dispose()

      h.assert_false(ma2._disposed(), "apply not match-disposed" + tag')
      _check_unavailable(h, ma2, "apply regex-dispose" + tag')
      ma2.dispose()
      h.assert_true(ma2._disposed(), "apply disposed after regex" + tag')

      h.assert_false(mi2._disposed(), "iter not match-disposed" + tag')
      _check_unavailable(h, mi2, "iter regex-dispose" + tag')
      mi2.dispose()
      h.assert_true(mi2._disposed(), "iter disposed after regex" + tag')

      let r3 = Regex("", jit)?
      _CheckJit(h, r3, jit)
      let me1 = _ExpectMatch(h, r3("a"), "me1" + tag')?
      h.assert_eq[USize](0, me1.start_pos(), "empty live start" + tag')
      h.assert_eq[USize](
        USize.max_value(), me1.end_pos(), "empty live end" + tag')
      h.assert_eq[USize](0, me1.end_pos_exclusive(), "empty live excl" + tag')
      me1.dispose()
      h.assert_eq[USize](0, me1.start_pos(), "empty match-disp start" + tag')
      h.assert_eq[USize](
        USize.max_value(), me1.end_pos(), "empty match-disp end" + tag')
      h.assert_eq[USize](
        0, me1.end_pos_exclusive(), "empty match-disp excl" + tag')

      let me2 = _ExpectMatch(h, r3("a"), "me2" + tag')?
      r3.dispose()
      h.assert_eq[USize](0, me2.start_pos(), "empty regex-disp start" + tag')
      h.assert_eq[USize](
        USize.max_value(), me2.end_pos(), "empty regex-disp end" + tag')
      h.assert_eq[USize](
        0, me2.end_pos_exclusive(), "empty regex-disp excl" + tag')
      me2.dispose()
    end

actor \nodoc\ _MatchGcHolder
  let _h: TestHelper
  let _jit_modes: Array[Bool] = [true; false]
  var _jit: Bool = true
  var _canary_stats: _AllocCounter = _AllocCounter
  var _kept_stats: _AllocCounter = _AllocCounter
  var _canary_gctx: Pointer[U8] = Pointer[U8]
  var _canary_cctx: Pointer[_CompileContext] = Pointer[_CompileContext]
  var _kept_gctx: Pointer[U8] = Pointer[U8]
  var _kept_cctx: Pointer[_CompileContext] = Pointer[_CompileContext]
  var _m_apply: (Match | None) = None
  var _m_iter: (Match | None) = None
  var _kept_frees_before_gc: USize = 0

  new create(h: TestHelper) =>
    _h = h
    _next_mode()

  fun _tag(): String =>
    " jit=" + _jit.string()

  fun ref _cleanup_contexts() =>
    if _canary_stats.frees == _canary_stats.allocs then
      if not _canary_cctx.is_null() then
        @pcre2_compile_context_free_8(_canary_cctx)
        _canary_cctx = Pointer[_CompileContext]
      end
      if not _canary_gctx.is_null() then
        @pcre2_general_context_free_8(_canary_gctx)
        _canary_gctx = Pointer[U8]
      end
    end
    if _kept_stats.frees == _kept_stats.allocs then
      if not _kept_cctx.is_null() then
        @pcre2_compile_context_free_8(_kept_cctx)
        _kept_cctx = Pointer[_CompileContext]
      end
      if not _kept_gctx.is_null() then
        @pcre2_general_context_free_8(_kept_gctx)
        _kept_gctx = Pointer[U8]
      end
    end

  fun ref _dispose_matches() =>
    match (_m_apply = None)
    | let m: Match => m.dispose()
    end
    match (_m_iter = None)
    | let m: Match => m.dispose()
    end

  fun ref _fail(msg: String) =>
    _h.fail(msg)
    _dispose_matches()
    _cleanup_contexts()
    _h.complete(false)

  be _next_mode() =>
    if _jit_modes.size() == 0 then
      _h.complete(true)
      return
    end
    try
      _jit = _jit_modes.shift()?
      let alloc_fn =
        @{(size: USize, data: _AllocCounter ref): Pointer[U8] =>
          data.allocs = data.allocs + 1
          @malloc(size)
        }
      let free_fn =
        @{(ptr: Pointer[U8], data: _AllocCounter ref) =>
          if not ptr.is_null() then
            data.frees = data.frees + 1
            @free(ptr)
          end
        }

      _canary_stats = _AllocCounter
      _kept_stats = _AllocCounter
      _canary_gctx =
        @pcre2_general_context_create_8(alloc_fn, free_fn, _canary_stats)
      _canary_cctx = @pcre2_compile_context_create_8(_canary_gctx)
      _kept_gctx =
        @pcre2_general_context_create_8(alloc_fn, free_fn, _kept_stats)
      _kept_cctx = @pcre2_compile_context_create_8(_kept_gctx)

      if _canary_gctx.is_null() or _canary_cctx.is_null() or
        _kept_gctx.is_null() or _kept_cctx.is_null()
      then
        _fail("failed to create PCRE2 contexts" + _tag())
        return
      end

      _canary_stats.reset()
      _kept_stats.reset()

      let canary =
        Regex._create_with_ccontext("(?<n>a+)(b)?", _jit, _canary_cctx)?
      _CheckJit(_h, canary, _jit)

      let r1 = Regex._create_with_ccontext("(?<n>a+)(b)?", _jit, _kept_cctx)?
      _CheckJit(_h, r1, _jit)
      let r2 = Regex._create_with_ccontext("(?<n>a+)(b)?", _jit, _kept_cctx)?
      _CheckJit(_h, r2, _jit)

      _m_apply = _ExpectMatch(_h, r1("xaaa"), "gc apply" + _tag())?
      _m_iter =
        _ExpectIterMatch(
          _h, r2.matches("xaaa").next()?, "gc iter" + _tag())?
      _kept_frees_before_gc = _kept_stats.frees

      if not _h.assert_true(
        _canary_stats.allocs > _canary_stats.frees,
        "canary allocated" + _tag())
      then
        _fail("canary did not allocate" + _tag())
        return
      end
      if not _h.assert_true(
        _kept_stats.allocs > _kept_frees_before_gc,
        "kept allocated" + _tag())
      then
        _fail("kept regexes did not allocate" + _tag())
        return
      end

      @pony_triggergc(@pony_ctx())
      _verify_kept()
    else
      _fail("setup failed" + _tag())
    end

  be _verify_kept() =>
    try
      let canary_ok =
        _h.assert_eq[USize](
          _canary_stats.allocs,
          _canary_stats.frees,
          "canary Regex finalized" + _tag())
      if not canary_ok then
        _dispose_matches()
        _cleanup_contexts()
        _h.complete(false)
        return
      end

      let kept_ok =
        _h.assert_eq[USize](
          _kept_frees_before_gc,
          _kept_stats.frees,
          "kept Regex freed while Match alive" + _tag())
      if not kept_ok then
        _dispose_matches()
        _cleanup_contexts()
        _h.complete(false)
        return
      end

      match (_m_apply, _m_iter)
      | (let ma: Match, let mi: Match) =>
        for (label, m) in [("apply", ma); ("iter", mi)].values() do
          let msg = label + _tag()
          _h.assert_eq[USize](3, m.end_pos(), msg + " end_pos")
          _h.assert_eq[String]("aaa", m(0)?, msg + " m(0)")
          _h.assert_eq[String]("aaa", m(1)?, msg + " m(1)")
          _h.assert_eq[String]("aaa", m.find("n")?, msg + " find")
          _h.assert_array_eq[String](["aaa"; ""], m.groups(), msg + " groups")
        end
      else
        error
      end

      _dispose_matches()
      @pony_triggergc(@pony_ctx())
      _verify_released()
    else
      _fail("verify kept failed" + _tag())
    end

  be _verify_released() =>
    let released_ok =
      _h.assert_eq[USize](
        _kept_stats.allocs,
        _kept_stats.frees,
        "kept Regex finalized after Match dropped" + _tag())
    _cleanup_contexts()
    if not released_ok then
      _h.complete(false)
      return
    end
    _next_mode()

class \nodoc\ iso _TestMatchKeepsRegexAlive is UnitTest
  """
  A live `Match` (from `Regex.apply` or `MatchIterator.next()`) keeps its
  `Regex` alive across actor GC, and the `Regex` is finalized once the `Match`
  is dropped.
  """
  fun name(): String => "regex/Match/keeps-regex-alive"

  fun apply(h: TestHelper) =>
    h.long_test(5_000_000_000)
    _MatchGcHolder(h)

class \nodoc\ iso _TestErrorClassifiers is UnitTest
  """
  Verifies `_ClassifyMatchError`, `_ClassifyReplaceError`, and
  `_ClassifyIndexError` across all PCRE2 negative error codes (`-1..-76`) and
  unknown codes.
  """
  fun name(): String => "regex/Regex/error-classifiers"

  fun apply(h: TestHelper) =>
    var code: I32 = -1
    while code >= -76 do
      let tag': String = "code=" + code.string()
      let expected_match: RegexMatchError =
        if (code <= -3) and (code >= -23) then
          RegexInvalidUtf8
        elseif (code == -33) or (code == -36) then
          RegexInvalidOffset
        elseif (code == -46) or (code == -47) or (code == -53) or (code == -63)
        then
          RegexLimitExceeded
        else
          RegexEngineError
        end
      h.assert_true(
        _ClassifyMatchError(code) is expected_match, "match " + tag')

      let expected_replace: RegexReplaceError =
        if (code <= -3) and (code >= -23) then
          RegexInvalidReplacement
        elseif (code == -35) or (code == -49) or (code == -50) or
          (code == -54) or (code == -55) or (code == -57) or
          (code == -58) or (code == -59) or (code == -69)
        then
          RegexInvalidReplacement
        elseif (code == -61) or (code == -70) then
          RegexLimitExceeded
        else
          expected_match
        end
      h.assert_true(
        _ClassifyReplaceError(code) is expected_replace, "replace " + tag')

      let expected_index: RegexIndexError =
        if code == -50 then
          RegexDuplicateCaptureName
        else
          RegexCaptureNotFound
        end
      h.assert_true(
        _ClassifyIndexError(code) is expected_index, "index " + tag')

      code = code - 1
    end

    for unknown in [I32(-100); I32(0); I32(1)].values() do
      let tag': String = "unknown=" + unknown.string()
      h.assert_true(
        _ClassifyMatchError(unknown) is RegexEngineError, "match " + tag')
      h.assert_true(
        _ClassifyReplaceError(unknown) is RegexEngineError, "replace " + tag')
      h.assert_true(
        _ClassifyIndexError(unknown) is RegexCaptureNotFound, "index " + tag')
    end

class \nodoc\ iso _TestMatchErrors is UnitTest
  """
  End-to-end verification of `RegexMatchError`, `RegexReplaceError`, and
  `RegexIndexError` across all `Regex` methods in both JIT and interpreter
  modes, including custom-allocator leak and OOM checks.
  """
  fun name(): String => "regex/Regex/match-errors"

  fun apply(h: TestHelper) ? =>
    let bad_utf8: String =
      String.from_array(recover val [as U8: 0xFF; 'a'] end)
    let bad_utf8_bytes: Array[U8] val = recover val [as U8: 0xFF; 'a'] end

    // Run the 10M default match-limit reproducer once; the (*LIMIT_MATCH=100)
    // block below covers both JIT and interpreter modes across all methods.
    let r_default_lim = Regex("^(?:(a+)+b|a+c)")?
    _CheckJit(h, r_default_lim, true)
    let default_subj: String = ("a" * 40) + "c"
    h.assert_true(
      r_default_lim.has_match(default_subj) is RegexLimitExceeded,
      "default match limit reproducer")
    r_default_lim.dispose()

    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      let r_lim = Regex("(*LIMIT_MATCH=100)(?:a+)+b", jit)?
      _CheckJit(h, r_lim, jit)
      let lim_s: String = ("a" * 20) + "cb"
      h.assert_true(
        r_lim.has_match(lim_s) is RegexLimitExceeded, "lim has_match" + tag')
      h.assert_true(r_lim(lim_s) is RegexLimitExceeded, "lim apply" + tag')
      _AssertIterErr(
        h, r_lim.matches(lim_s), RegexLimitExceeded, "lim matches" + tag')?
      h.assert_true(
        r_lim.split(lim_s) is RegexLimitExceeded, "lim split" + tag')
      h.assert_true(
        r_lim.replace(lim_s, "X") is RegexLimitExceeded,
        "lim replace single" + tag')
      h.assert_true(
        r_lim.replace(lim_s, "X" where global = true) is RegexLimitExceeded,
        "lim replace global" + tag')
      r_lim.dispose()

      let r_lim2 = Regex("(*LIMIT_MATCH=100)x|(?:a+)+b", jit)?
      _CheckJit(h, r_lim2, jit)
      let lim2_s: String = "x " + lim_s
      let it_lim2 = r_lim2.matches(lim2_s)
      h.assert_true(it_lim2.has_next(), "lim2 has 1st" + tag')
      let m_lim2 = _ExpectIterMatch(h, it_lim2.next()?, "lim2 1st" + tag')?
      h.assert_eq[String]("x", m_lim2(0)?, "lim2 1st text" + tag')
      m_lim2.dispose()
      _AssertIterErr(h, it_lim2, RegexLimitExceeded, "lim2 2nd" + tag')?
      h.assert_true(
        r_lim2.split(lim2_s) is RegexLimitExceeded, "lim2 split" + tag')
      let r_lim2_single =
        _ExpectReplace(h, r_lim2.replace(lim2_s, "Y"), "lim2 single" + tag')?
      h.assert_eq[String]("Y " + lim_s, consume r_lim2_single, "lim2 s" + tag')
      h.assert_true(
        r_lim2.replace(lim2_s, "Y" where global = true) is RegexLimitExceeded,
        "lim2 global" + tag')
      r_lim2.dispose()

      // PCRE2's JIT does not enforce LIMIT_DEPTH or LIMIT_HEAP; only the
      // interpreter does.
      if not jit then
        let r_depth = Regex("(*LIMIT_DEPTH=2)(?:a|b)*c", false)?
        _CheckJit(h, r_depth, false)
        h.assert_true(
          r_depth.has_match("aaaaac") is RegexLimitExceeded,
          "depth has_match")
        h.assert_true(r_depth("aaaaac") is RegexLimitExceeded, "depth apply")
        _AssertIterErr(
          h, r_depth.matches("aaaaac"), RegexLimitExceeded, "depth matches")?
        h.assert_true(
          r_depth.split("aaaaac") is RegexLimitExceeded, "depth split")
        h.assert_true(
          r_depth.replace("aaaaac", "X") is RegexLimitExceeded,
          "depth replace single")
        h.assert_true(
          r_depth.replace("aaaaac", "X" where global = true) is
            RegexLimitExceeded,
          "depth replace global")
        r_depth.dispose()

        let r_heap = Regex("(*LIMIT_HEAP=1)(a|b)*c", false)?
        _CheckJit(h, r_heap, false)
        let heap_s: String = ("a" * 200) + "c"
        h.assert_true(
          r_heap.has_match(heap_s) is RegexLimitExceeded, "heap has_match")
        h.assert_true(r_heap(heap_s) is RegexLimitExceeded, "heap apply")
        _AssertIterErr(
          h, r_heap.matches(heap_s), RegexLimitExceeded, "heap matches")?
        h.assert_true(r_heap.split(heap_s) is RegexLimitExceeded, "heap split")
        h.assert_true(
          r_heap.replace(heap_s, "X") is RegexLimitExceeded,
          "heap replace single")
        h.assert_true(
          r_heap.replace(heap_s, "X" where global = true) is RegexLimitExceeded,
          "heap replace global")
        r_heap.dispose()
      end

      let r_rloop = Regex("(?<a>(?&b))(?<b>(?&a))", jit)?
      _CheckJit(h, r_rloop, jit)
      h.assert_true(
        r_rloop.has_match("aaa") is RegexEngineError, "rloop has_match" + tag')
      h.assert_true(r_rloop("aaa") is RegexEngineError, "rloop apply" + tag')
      _AssertIterErr(
        h, r_rloop.matches("aaa"), RegexEngineError, "rloop matches" + tag')?
      h.assert_true(
        r_rloop.split("aaa") is RegexEngineError, "rloop split" + tag')
      h.assert_true(
        r_rloop.replace("aaa", "X") is RegexEngineError,
        "rloop replace single" + tag')
      h.assert_true(
        r_rloop.replace("aaa", "X" where global = true) is RegexEngineError,
        "rloop replace global" + tag')
      r_rloop.dispose()

      let r_a = Regex("a", jit)?
      _CheckJit(h, r_a, jit)
      h.assert_true(
        r_a.has_match(bad_utf8) is RegexInvalidUtf8, "utf8 has_match" + tag')
      h.assert_true(
        r_a(bad_utf8_bytes) is RegexInvalidUtf8, "utf8 apply" + tag')
      _AssertIterErr(
        h, r_a.matches(bad_utf8), RegexInvalidUtf8, "utf8 matches" + tag')?
      h.assert_true(
        r_a.split(bad_utf8) is RegexInvalidUtf8, "utf8 split" + tag')
      h.assert_true(
        r_a.replace(bad_utf8, "X") is RegexInvalidUtf8,
        "utf8 replace single" + tag')
      h.assert_true(
        r_a.replace(bad_utf8, "X" where global = true) is RegexInvalidUtf8,
        "utf8 replace global" + tag')

      h.assert_false(
        _ExpectBool(h, r_a.has_match("ab", 2), "size has_match" + tag')?,
        "size has_match" + tag')
      h.assert_true(
        r_a.has_match("ab", 3) is RegexInvalidOffset,
        "size+1 has_match" + tag')
      h.assert_true(
        r_a.has_match("ab", 5) is RegexInvalidOffset, "off has_match" + tag')
      h.assert_true(
        r_a.has_match("éa", 1) is RegexInvalidOffset, "mid has_match" + tag')
      h.assert_true(r_a("ab", 3) is RegexInvalidOffset, "size+1 apply" + tag')
      h.assert_true(r_a("ab", 5) is RegexInvalidOffset, "off apply" + tag')
      h.assert_true(r_a("éa", 1) is RegexInvalidOffset, "mid apply" + tag')
      _AssertIterErr(
        h, r_a.matches("ab", 3), RegexInvalidOffset, "size+1 matches" + tag')?
      _AssertIterErr(
        h, r_a.matches("ab", 5), RegexInvalidOffset, "off matches" + tag')?
      _AssertIterErr(
        h, r_a.matches("éa", 1), RegexInvalidOffset, "mid matches" + tag')?
      h.assert_true(
        r_a.split("ab", 3) is RegexInvalidOffset, "size+1 split" + tag')
      h.assert_true(
        r_a.split("ab", 5) is RegexInvalidOffset, "off split" + tag')
      h.assert_true(
        r_a.split("éa", 1) is RegexInvalidOffset, "mid split" + tag')
      h.assert_array_eq[String](
        Array[String],
        _ExpectSplit(
          h, r_a.split(bad_utf8, bad_utf8.size()), "split skip utf8" + tag')?,
        "split skip utf8" + tag')
      let bad_end: String =
        String.from_array(recover val [as U8: 'a'; 0xFF] end)
      let r_lb = Regex("(?<=.)", jit)?
      _CheckJit(h, r_lb, jit)
      h.assert_true(
        r_lb.has_match(bad_end, bad_end.size()) is RegexInvalidUtf8,
        "lb utf8 control" + tag')
      h.assert_array_eq[String](
        Array[String],
        _ExpectSplit(
          h, r_lb.split(bad_end, bad_end.size()), "split lb utf8" + tag')?,
        "split lb utf8" + tag')
      r_lb.dispose()

      h.assert_true(
        r_a.replace("ab", "X", 2) is RegexNoMatch,
        "size replace single" + tag')
      h.assert_true(
        r_a.replace("ab", "X", 3) is RegexInvalidOffset,
        "size+1 replace single" + tag')
      h.assert_true(
        r_a.replace("ab", "X", 5) is RegexInvalidOffset,
        "off replace single" + tag')
      h.assert_true(
        r_a.replace("éa", "X", 1) is RegexInvalidOffset,
        "mid replace single" + tag')
      h.assert_true(
        r_a.replace("ab", "X", 3 where global = true) is RegexInvalidOffset,
        "size+1 replace global" + tag')
      h.assert_true(
        r_a.replace("ab", "X", 5 where global = true) is RegexInvalidOffset,
        "off replace global" + tag')
      h.assert_true(
        r_a.replace("éa", "X", 1 where global = true) is RegexInvalidOffset,
        "mid replace global" + tag')

      h.assert_true(
        r_a.replace("aaa", "${bad") is RegexInvalidReplacement,
        "bad syntax single" + tag')
      h.assert_true(
        r_a.replace("aaa", "${bad" where global = true) is
          RegexInvalidReplacement,
        "bad syntax global" + tag')
      h.assert_true(
        r_a.replace("aaa", "$99") is RegexInvalidReplacement,
        "bad cap single" + tag')
      h.assert_true(
        r_a.replace("aaa", "$99" where global = true) is
          RegexInvalidReplacement,
        "bad cap global" + tag')
      h.assert_true(
        r_a.replace("aaa", bad_utf8) is RegexInvalidReplacement,
        "bad val utf8 single" + tag')
      h.assert_true(
        r_a.replace("aaa", bad_utf8 where global = true) is
          RegexInvalidReplacement,
        "bad val utf8 global" + tag')
      for bad_rep in ["$"; "${}"; "${missing}"].values() do
        h.assert_true(
          r_a.replace("aaa", bad_rep) is RegexInvalidReplacement,
          "bad rep single " + bad_rep + tag')
        h.assert_true(
          r_a.replace("aaa", bad_rep where global = true) is
            RegexInvalidReplacement,
          "bad rep global " + bad_rep + tag')
      end

      h.assert_true(
        r_a.replace("bbb", "${bad") is RegexNoMatch,
        "lazy syntax single" + tag')
      h.assert_true(
        r_a.replace("bbb", "${bad" where global = true) is RegexNoMatch,
        "lazy syntax global" + tag')
      h.assert_true(
        r_a.replace("bbb", bad_utf8) is RegexNoMatch,
        "lazy utf8 single" + tag')
      h.assert_true(
        r_a.replace("bbb", bad_utf8 where global = true) is RegexNoMatch,
        "lazy utf8 global" + tag')

      h.assert_true(
        r_a.replace(bad_utf8, bad_utf8) is RegexInvalidUtf8,
        "subj utf8 before val utf8 single" + tag')
      h.assert_true(
        r_a.replace(bad_utf8, bad_utf8 where global = true) is
          RegexInvalidUtf8,
        "subj utf8 before val utf8 global" + tag')
      h.assert_true(
        r_a.replace(bad_utf8, "${bad") is RegexInvalidUtf8,
        "subj utf8 before bad syntax single" + tag')
      h.assert_true(
        r_a.replace(bad_utf8, "${bad" where global = true) is
          RegexInvalidUtf8,
        "subj utf8 before bad syntax global" + tag')
      h.assert_true(
        r_a.replace("ab", "${bad", 5) is RegexInvalidOffset,
        "bad off before bad syntax single" + tag')
      h.assert_true(
        r_a.replace("ab", "${bad", 5 where global = true) is
          RegexInvalidOffset,
        "bad off before bad syntax global" + tag')
      h.assert_true(
        r_a.replace("ab", bad_utf8, 5) is RegexInvalidOffset,
        "bad off before val utf8 single" + tag')
      h.assert_true(
        r_a.replace("ab", bad_utf8, 5 where global = true) is
          RegexInvalidOffset,
        "bad off before val utf8 global" + tag')

      r_a.dispose()
      h.assert_true(
        r_a.has_match("a") is RegexDisposed, "disposed has_match" + tag')
      h.assert_true(
        r_a.has_match("a", 5) is RegexDisposed,
        "disposed has_match bad off" + tag')
      h.assert_true(
        r_a.has_match(bad_utf8) is RegexDisposed,
        "disposed has_match bad utf8" + tag')
      h.assert_true(r_a("a") is RegexDisposed, "disposed apply" + tag')
      h.assert_true(
        r_a("a", 5) is RegexDisposed, "disposed apply bad off" + tag')
      h.assert_true(
        r_a(bad_utf8) is RegexDisposed, "disposed apply bad utf8" + tag')
      _AssertIterErr(
        h, r_a.matches("a"), RegexDisposed, "disposed matches" + tag')?
      h.assert_true(r_a.split("a") is RegexDisposed, "disposed split" + tag')
      h.assert_true(
        r_a.replace("a", "X") is RegexDisposed,
        "disposed replace single" + tag')
      h.assert_true(
        r_a.replace(bad_utf8, "${bad", 5) is RegexDisposed,
        "disposed replace invalid single" + tag')
      h.assert_true(
        r_a.replace("a", "X" where global = true) is RegexDisposed,
        "disposed replace global" + tag')
      h.assert_true(
        r_a.replace(bad_utf8, "${bad", 5 where global = true) is RegexDisposed,
        "disposed replace invalid global" + tag')
      h.assert_true(r_a.index("x") is RegexDisposed, "disposed index" + tag')

      let r_bsk_rev = Regex._create_allow_lookaround_bsk("(?=ab\\K)a", jit)?
      _CheckJit(h, r_bsk_rev, jit)
      h.assert_true(
        r_bsk_rev.replace("ab", "X") is RegexEngineError,
        "single bsk start > end" + tag')
      r_bsk_rev.dispose()

      let r_bsk_lb = Regex._create_allow_lookaround_bsk("(?<=\\Ka)a", jit)?
      _CheckJit(h, r_bsk_lb, jit)
      h.assert_true(
        r_bsk_lb.replace("aaa", "X", 1) is RegexEngineError,
        "single bsk start < offset" + tag')
      h.assert_true(
        r_bsk_lb.replace("aaa", "X", 1 where global = true) is RegexEngineError,
        "global bsk start < offset" + tag')
      r_bsk_lb.dispose()

      let r_unset = Regex("a|(b)", jit)?
      _CheckJit(h, r_unset, jit)
      h.assert_true(
        r_unset.replace("a", "$1") is RegexInvalidReplacement,
        "unset 1st single" + tag')
      let ok_single =
        _ExpectReplace(h, r_unset.replace("ba", "$1"), "unset 1st ok" + tag')?
      h.assert_eq[String]("ba", consume ok_single, "unset 1st ok" + tag')
      h.assert_true(
        r_unset.replace("ba", "$1" where global = true) is
          RegexInvalidReplacement,
        "unset 2nd global" + tag')
      r_unset.dispose()

      let r_dup = Regex("(?J)(?<d>a)?(?<d>b)?", jit)?
      _CheckJit(h, r_dup, jit)
      let dup_first =
        _ExpectReplace(h, r_dup.replace("ab", "${d}"), "dup first" + tag')?
      h.assert_eq[String]("a", consume dup_first, "dup first" + tag')
      let dup_second =
        _ExpectReplace(h, r_dup.replace("b", "${d}"), "dup second" + tag')?
      h.assert_eq[String]("b", consume dup_second, "dup second" + tag')
      h.assert_true(
        r_dup.replace("c", "${d}") is RegexInvalidReplacement,
        "dup unset" + tag')
      r_dup.dispose()

      let r_idx = Regex("(?J)(?<d>a)(?<u>b)|(?<d>c)", jit)?
      _CheckJit(h, r_idx, jit)
      h.assert_eq[USize](
        2,
        _ExpectIndex(h, r_idx.index("u"), "idx ok" + tag')?,
        "idx ok" + tag')
      h.assert_true(
        r_idx.index("missing") is RegexCaptureNotFound, "idx missing" + tag')
      h.assert_true(
        r_idx.index("u\0x") is RegexCaptureNotFound, "idx nul" + tag')
      h.assert_true(
        r_idx.index("d") is RegexDuplicateCaptureName, "idx dup" + tag')
      r_idx.dispose()
      h.assert_true(r_idx.index("u") is RegexDisposed, "idx disposed" + tag')
      h.assert_true(
        r_idx.index("u\0x") is RegexDisposed, "idx disposed nul" + tag')
    end

    let alloc_fn =
      @{(size: USize, data: _AllocCounter ref): Pointer[U8] =>
        data.attempts = data.attempts + 1
        if data.fail then return Pointer[U8] end
        data.allocs = data.allocs + 1
        @malloc(size)
      }
    let free_fn =
      @{(ptr: Pointer[U8], data: _AllocCounter ref) =>
        if not ptr.is_null() then
          data.frees = data.frees + 1
          @free(ptr)
        end
      }
    let stats: _AllocCounter ref = _AllocCounter
    let gctx = @pcre2_general_context_create_8(alloc_fn, free_fn, stats)
    h.assert_false(gctx.is_null(), "general context created")
    let cctx = @pcre2_compile_context_create_8(gctx)
    h.assert_false(cctx.is_null(), "compile context created")

    let lim2_alloc_s: String = "x " + ("a" * 20) + "cb"
    var ok = true
    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()
      stats.reset()
      try
        let ra = Regex._create_with_ccontext("a", jit, cctx)?
        try
          _CheckJit(h, ra, jit)

          stats.reset()
          h.assert_true(
            _ExpectBool(h, ra.has_match("a"), "hm match" + tag')?,
            "hm match" + tag')
          h.assert_true(stats.allocs > 0, "hm match allocs" + tag')
          h.assert_eq[USize](stats.allocs, stats.frees, "hm match freed" + tag')

          stats.reset()
          h.assert_false(
            _ExpectBool(h, ra.has_match("b"), "hm nomatch" + tag')?,
            "hm nomatch" + tag')
          h.assert_true(stats.allocs > 0, "hm nomatch allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "hm nomatch freed" + tag')

          stats.reset()
          h.assert_true(
            ra.has_match(bad_utf8) is RegexInvalidUtf8, "hm err" + tag')
          h.assert_true(stats.allocs > 0, "hm err allocs" + tag')
          h.assert_eq[USize](stats.allocs, stats.frees, "hm err freed" + tag')

          stats.reset()
          h.assert_true(ra("b") is RegexNoMatch, "apply nomatch" + tag')
          h.assert_true(stats.allocs > 0, "apply nomatch allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "apply nomatch freed" + tag')

          stats.reset()
          h.assert_true(ra(bad_utf8) is RegexInvalidUtf8, "apply err" + tag')
          h.assert_true(stats.allocs > 0, "apply err allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "apply err freed" + tag')

          stats.reset()
          _AssertIterErr(
            h, ra.matches(bad_utf8), RegexInvalidUtf8, "iter err" + tag')?
          h.assert_true(stats.allocs > 0, "iter err allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "iter err freed" + tag')

          stats.reset()
          h.assert_true(
            ra.split(bad_utf8) is RegexInvalidUtf8, "split err" + tag')
          h.assert_true(stats.allocs > 0, "split err allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "split err freed" + tag')

          stats.reset()
          let rs_ok =
            _ExpectReplace(h, ra.replace("a", "X"), "single ok" + tag')?
          h.assert_eq[String]("X", consume rs_ok, "single ok" + tag')
          h.assert_true(stats.allocs > 0, "single ok allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "single ok freed" + tag')

          stats.reset()
          h.assert_true(
            ra.replace(bad_utf8, "X") is RegexInvalidUtf8, "single utf8" + tag')
          h.assert_true(stats.allocs > 0, "single utf8 allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "single utf8 freed" + tag')

          stats.reset()
          h.assert_true(
            ra.replace("a", "${bad") is RegexInvalidReplacement,
            "single bad repl" + tag')
          h.assert_true(stats.allocs > 0, "single bad repl allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "single bad repl freed" + tag')

          stats.reset()
          h.assert_true(
            ra.replace("bbb", "${bad") is RegexNoMatch,
            "lazy single alloc" + tag')
          h.assert_true(stats.allocs > 0, "lazy single allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "lazy single freed" + tag')

          stats.reset()
          h.assert_true(
            ra.replace("bbb", bad_utf8 where global = true) is RegexNoMatch,
            "lazy global alloc" + tag')
          h.assert_true(stats.allocs > 0, "lazy global allocs" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "lazy global freed" + tag')

          stats.reset()
          h.assert_array_eq[String](
            Array[String],
            _ExpectSplit(h, ra.split("abc", 3), "split at end" + tag')?,
            "split at end" + tag')
          h.assert_eq[USize](0, stats.allocs, "split at end allocs" + tag')
          h.assert_eq[USize](0, stats.frees, "split at end frees" + tag')

          stats.reset()
          stats.fail = true
          h.assert_true(
            ra.has_match("a") is RegexEngineError, "oom has_match" + tag')
          h.assert_true(ra("a") is RegexEngineError, "oom apply" + tag')
          _AssertIterErr(
            h, ra.matches("a"), RegexEngineError, "oom matches" + tag')?
          h.assert_true(ra.split("a") is RegexEngineError, "oom split" + tag')
          h.assert_true(
            ra.replace("a", "X") is RegexEngineError,
            "oom replace single" + tag')
          h.assert_true(
            ra.replace("a", "X" where global = true) is RegexEngineError,
            "oom replace global" + tag')
          stats.fail = false
          h.assert_true(stats.attempts >= 6, "oom attempted" + tag')
          h.assert_eq[USize](0, stats.allocs, "oom zero allocs" + tag')
          h.assert_eq[USize](0, stats.frees, "oom zero frees" + tag')
        else
          stats.fail = false
          ok = false
        end
        ra.dispose()

        let rl2 =
          Regex._create_with_ccontext("(*LIMIT_MATCH=10)x|(?:a+)+b", jit, cctx)?
        _CheckJit(h, rl2, jit)
        stats.reset()
        h.assert_true(
          rl2.split(lim2_alloc_s) is RegexLimitExceeded,
          "2nd split err" + tag')
        h.assert_true(stats.allocs > 0, "2nd split allocs" + tag')
        h.assert_eq[USize](
          stats.allocs, stats.frees, "2nd split freed" + tag')

        stats.reset()
        h.assert_true(
          rl2.replace(lim2_alloc_s, "Y" where global = true) is
            RegexLimitExceeded,
          "2nd global lim err" + tag')
        h.assert_true(stats.allocs > 0, "2nd global lim allocs" + tag')
        h.assert_eq[USize](
          stats.allocs, stats.frees, "2nd global lim freed" + tag')
        rl2.dispose()

        let ru2 = Regex._create_with_ccontext("a|(b)", jit, cctx)?
        _CheckJit(h, ru2, jit)
        stats.reset()
        h.assert_true(
          ru2.replace("ba", "$1" where global = true) is
            RegexInvalidReplacement,
          "2nd global unset err" + tag')
        h.assert_true(stats.allocs > 0, "2nd global unset allocs" + tag')
        h.assert_eq[USize](
          stats.allocs, stats.frees, "2nd global unset freed" + tag')
        ru2.dispose()
      else
        stats.fail = false
        ok = false
      end
    end

    @pcre2_compile_context_free_8(cctx)
    @pcre2_general_context_free_8(gctx)
    if not ok then
      error
    end

class \nodoc\ iso _TestReplaceAndEmptyBuffers is UnitTest
  """
  Verifies single and global `Regex.replace` behavior across `ByteSeq box`
  inputs, `Array[U8] iso` outputs, `_AppendBytes` growth and overflow guards,
  and null-backed empty buffers via `_NonNullPtr`.
  """
  fun name(): String => "regex/Regex/replace-and-empty-buffers"

  fun apply(h: TestHelper) ? =>
    let empty_arr: Array[U8] val = recover val Array[U8] end
    let empty_arr_str: String = String.from_array(empty_arr)
    let empty_iso_str: String ref =
      String.from_iso_array(recover iso Array[U8] end)
    let empty_trimmed = String .> trim_in_place(0, 0)
    h.assert_true(empty_arr.cpointer().is_null(), "empty_arr ptr null")
    h.assert_true(empty_arr_str.cpointer().is_null(), "empty_arr_str ptr null")
    h.assert_true(empty_iso_str.cpointer().is_null(), "empty_iso_str ptr null")
    h.assert_false(
      empty_trimmed.cpointer().is_null(), "empty_trimmed ptr non-null")
    h.assert_false(_NonNullPtr(empty_arr).is_null(), "nonnull empty_arr")
    h.assert_false(
      _NonNullPtr(empty_arr_str).is_null(), "nonnull empty_arr_str")
    h.assert_false(
      _NonNullPtr(empty_iso_str).is_null(), "nonnull empty_iso_str")
    h.assert_true(
      _NonNullPtr(empty_trimmed) == empty_trimmed.cpointer(),
      "nonnull preserves non-null empty")
    let non_empty: String = "a"
    h.assert_true(
      _NonNullPtr(non_empty) == non_empty.cpointer(),
      "nonnull preserves non-empty")

    h.assert_true(
      _AppendBytes[String iso](
        recover String .> append("ab") end,
        "".cpointer(),
        USize.max_value()) is RegexEngineError,
      "append string overflow")
    h.assert_true(
      _AppendBytes[String iso](
        recover String .> append("ab") end,
        "".cpointer(),
        USize.max_value() - 3) is RegexEngineError,
      "append string near max")
    h.assert_true(
      _AppendBytes[Array[U8] iso](
        recover Array[U8] .> append("ab") end,
        "".cpointer(),
        USize.max_value()) is RegexEngineError,
      "append array overflow")
    h.assert_true(
      _AppendBytes.pair[String iso](
        recover String .> append("ab") end,
        "".cpointer(),
        USize.max_value(),
        "".cpointer(),
        0) is RegexEngineError,
      "append pair len1 overflow")
    h.assert_true(
      _AppendBytes.pair[String iso](
        recover String .> append("ab") end,
        "x".cpointer(),
        1,
        "".cpointer(),
        USize.max_value()) is RegexEngineError,
      "append pair len2 overflow")
    match \exhaustive\ _AppendBytes[Array[U8] iso](
      recover Array[U8] .> append("ab") end, Pointer[U8], 0)
    | let a0: Array[U8] iso =>
      h.assert_array_eq[U8]("ab".array(), consume a0, "append array len 0")
    | RegexEngineError =>
      h.fail("append array len 0 failed: engine")
    end

    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      let r_a = Regex("a", jit)?
      _CheckJit(h, r_a, jit)
      h.assert_false(
        _ExpectBool(h, r_a.has_match("ab", 1), "valid off false" + tag')?,
        "valid off false" + tag')
      h.assert_true(
        _ExpectBool(h, r_a.has_match("ba", 1), "valid off true" + tag')?,
        "valid off true" + tag')
      let off_s =
        _ExpectReplace(h, r_a.replace("aaa", "X", 1), "off single" + tag')?
      h.assert_eq[String]("aXa", consume off_s, "off single" + tag')
      let off_g =
        _ExpectReplace(
          h,
          r_a.replace("aaa", "X", 1 where global = true),
          "off global" + tag')?
      h.assert_eq[String]("aXX", consume off_g, "off global" + tag')

      let a1 =
        _ExpectReplaceBytes(
          h, r_a.replace[Array[U8] iso]("aba", "X"), "arr single" + tag')?
      h.assert_array_eq[U8]("Xba".array(), consume a1, "arr single" + tag')
      let a2 =
        _ExpectReplaceBytes(
          h,
          r_a.replace[Array[U8] iso]("aba", "X" where global = true),
          "arr global" + tag')?
      h.assert_array_eq[U8]("XbX".array(), consume a2, "arr global" + tag')
      let z100: String = "z" * 100
      let a_grow =
        _ExpectReplaceBytes(
          h,
          r_a.replace[Array[U8] iso]("aa", z100 where global = true),
          "arr grow" + tag')?
      h.assert_array_eq[U8](
        (z100 + z100).array(), consume a_grow, "arr grow" + tag')
      let a_es =
        _ExpectReplaceBytes(
          h, r_a.replace[Array[U8] iso]("aba", ""), "arr empty s" + tag')?
      h.assert_array_eq[U8]("ba".array(), consume a_es, "arr empty s" + tag')
      let a_eg =
        _ExpectReplaceBytes(
          h,
          r_a.replace[Array[U8] iso]("aba", "" where global = true),
          "arr empty g" + tag')?
      h.assert_array_eq[U8]("b".array(), consume a_eg, "arr empty g" + tag')

      let s_ref = String .> append("a,a")
      let a_ref = Array[U8] .> append("a,a")
      let a_val: Array[U8] val = "a,a".array()
      let v_ref = String .> append("Z")
      h.assert_true(
        _ExpectBool(h, r_a.has_match(s_ref), "has_match String ref" + tag')?,
        "has_match String ref" + tag')
      h.assert_true(
        _ExpectBool(h, r_a.has_match(a_ref), "has_match Array ref" + tag')?,
        "has_match Array ref" + tag')
      h.assert_array_eq[String](
        [""; ","],
        _ExpectSplit(h, r_a.split(s_ref), "split String ref" + tag')?,
        "split String ref" + tag')
      let rs1 =
        _ExpectReplace(
          h, r_a.replace(s_ref, v_ref), "replace String ref single" + tag')?
      h.assert_eq[String](
        "Z,a", consume rs1, "replace String ref single" + tag')
      let rs_av =
        _ExpectReplace(
          h, r_a.replace(a_val, v_ref), "replace Array val single" + tag')?
      h.assert_eq[String](
        "Z,a", consume rs_av, "replace Array val single" + tag')
      let rs_ar =
        _ExpectReplace(
          h, r_a.replace(a_ref, v_ref), "replace Array ref single" + tag')?
      h.assert_eq[String](
        "Z,a", consume rs_ar, "replace Array ref single" + tag')
      let rs2 =
        _ExpectReplace(
          h,
          r_a.replace(a_ref, v_ref where global = true),
          "replace Array ref global" + tag')?
      h.assert_eq[String]("Z,Z", consume rs2, "replace Array ref global" + tag')
      let rs_empty =
        _ExpectReplace(
          h, r_a.replace("a,a", ""), "replace empty val single" + tag')?
      h.assert_eq[String](",a", consume rs_empty, "replace empty val" + tag')

      h.assert_false(
        _ExpectBool(h, r_a.has_match(empty_arr), "empty arr has_match" + tag')?,
        "empty arr has_match" + tag')
      h.assert_false(
        _ExpectBool(
          h, r_a.has_match(empty_arr_str), "empty arr str has_match" + tag')?,
        "empty arr str has_match" + tag')
      h.assert_false(
        _ExpectBool(
          h, r_a.has_match(empty_trimmed), "empty trimmed has_match" + tag')?,
        "empty trimmed has_match" + tag')
      h.assert_true(r_a(empty_arr) is RegexNoMatch, "empty arr apply" + tag')
      h.assert_true(
        r_a(empty_arr_str) is RegexNoMatch, "empty arr str apply" + tag')
      h.assert_false(
        r_a.matches(empty_arr).has_next(), "empty arr matches" + tag')
      h.assert_true(
        r_a.replace(empty_arr, "X") is RegexNoMatch,
        "empty arr replace subj" + tag')
      let rep_empty_val_s =
        _ExpectReplace(
          h, r_a.replace("aba", empty_arr), "empty arr val single" + tag')?
      h.assert_eq[String](
        "ba", consume rep_empty_val_s, "empty arr val single" + tag')
      let rep_empty_val_g =
        _ExpectReplace(
          h,
          r_a.replace("aba", empty_arr where global = true),
          "empty arr val global" + tag')?
      h.assert_eq[String](
        "b", consume rep_empty_val_g, "empty arr val global" + tag')
      r_a.dispose()

      let r_empty_pat = Regex(empty_arr, jit)?
      _CheckJit(h, r_empty_pat, jit)
      h.assert_true(
        _ExpectBool(
          h, r_empty_pat.has_match("ab", 2), "empty pat at size" + tag')?,
        "empty pat at size" + tag')
      h.assert_true(
        _ExpectBool(
          h, r_empty_pat.has_match(empty_arr), "empty pat arr" + tag')?,
        "empty pat arr" + tag')
      h.assert_true(
        _ExpectBool(
          h, r_empty_pat.has_match(empty_arr_str), "empty pat arr str" + tag')?,
        "empty pat arr str" + tag')
      h.assert_true(
        _ExpectBool(
          h, r_empty_pat.has_match(empty_trimmed), "empty pat trimmed" + tag')?,
        "empty pat trimmed" + tag')
      let m_ea = _ExpectMatch(h, r_empty_pat(empty_arr), "empty apply" + tag')?
      h.assert_eq[USize](0, m_ea.start_pos(), "empty apply pos" + tag')
      m_ea.dispose()
      let it_ea = r_empty_pat.matches(empty_arr)
      h.assert_true(it_ea.has_next(), "empty iter has_next" + tag')
      let m_eai = _ExpectIterMatch(h, it_ea.next()?, "empty iter next" + tag')?
      h.assert_eq[USize](0, m_eai.start_pos(), "empty iter pos" + tag')
      m_eai.dispose()
      h.assert_false(it_ea.has_next(), "empty iter done" + tag')
      let rep_ea_s =
        _ExpectReplace(
          h, r_empty_pat.replace(empty_arr, "X"), "empty subj single" + tag')?
      h.assert_eq[String]("X", consume rep_ea_s, "empty subj single" + tag')
      let rep_ea_g =
        _ExpectReplace(
          h,
          r_empty_pat.replace(empty_arr, "X" where global = true),
          "empty subj global" + tag')?
      h.assert_eq[String]("X", consume rep_ea_g, "empty subj global" + tag')
      let rep_ea_e =
        _ExpectReplace(
          h,
          r_empty_pat.replace(empty_arr, empty_arr),
          "empty both single" + tag')?
      h.assert_eq[String]("", consume rep_ea_e, "empty both single" + tag')
      r_empty_pat.dispose()

      let r_astar = Regex("a*", jit)?
      _CheckJit(h, r_astar, jit)
      let s_e0 =
        _ExpectReplace(h, r_astar.replace("", "X"), "single empty 0" + tag')?
      h.assert_eq[String]("X", consume s_e0, "single empty 0" + tag')
      let s_ebaa =
        _ExpectReplace(
          h, r_astar.replace("baa", "X"), "single empty baa" + tag')?
      h.assert_eq[String]("Xbaa", consume s_ebaa, "single empty baa" + tag')
      let s_emid =
        _ExpectReplace(
          h, r_astar.replace("bb", "X", 1), "single empty mid" + tag')?
      h.assert_eq[String]("bXb", consume s_emid, "single empty mid" + tag')
      let s_eend =
        _ExpectReplace(
          h, r_astar.replace("aaa", "X", 3), "single empty end" + tag')?
      h.assert_eq[String]("aaaX", consume s_eend, "single empty end" + tag')
      r_astar.dispose()

      let r_whole = Regex("^a+$", jit)?
      _CheckJit(h, r_whole, jit)
      let s_whole =
        _ExpectReplace(h, r_whole.replace("aaaa", "X"), "single whole" + tag')?
      h.assert_eq[String]("X", consume s_whole, "single whole" + tag')
      r_whole.dispose()

      let r_word = Regex("(?<w>[a-z]+)", jit)?
      _CheckJit(h, r_word, jit)
      let s_br =
        _ExpectReplace(
          h, r_word.replace("hi yo", "[$1:${w}:$$:$0]"), "single br" + tag')?
      h.assert_eq[String]("[hi:hi:$:hi] yo", consume s_br, "single br" + tag')
      let c100: String = "c" * 100
      let s_grow =
        _ExpectReplace(h, r_word.replace(c100, "$1$1$1"), "single grow" + tag')?
      h.assert_eq[String](
        c100 + c100 + c100, consume s_grow, "single grow" + tag')
      r_word.dispose()

      let r_bsk = Regex("a\\Kb", jit)?
      _CheckJit(h, r_bsk, jit)
      let bsk0 =
        _ExpectReplace(h, r_bsk.replace("xababy", "Z"), "single bsk 0" + tag')?
      h.assert_eq[String]("xaZaby", consume bsk0, "single bsk 0" + tag')
      let bsk1 =
        _ExpectReplace(
          h, r_bsk.replace("xababy", "Z", 2), "single bsk off" + tag')?
      h.assert_eq[String]("xabaZy", consume bsk1, "single bsk off" + tag')
      r_bsk.dispose()

      let r_utf = Regex("é|😀", jit)?
      _CheckJit(h, r_utf, jit)
      let u0 =
        _ExpectReplace(h, r_utf.replace("aéb😀c", "λ"), "single utf 0" + tag')?
      h.assert_eq[String]("aλb😀c", consume u0, "single utf 0" + tag')
      let u1 =
        _ExpectReplace(
          h, r_utf.replace("aéb😀c", "λ", 3), "single utf off" + tag')?
      h.assert_eq[String]("aébλc", consume u1, "single utf off" + tag')
      r_utf.dispose()

      let r_nul = Regex("(x\\0y)", jit)?
      _CheckJit(h, r_nul, jit)
      let nul_subj: String = "a\0x\0y\0x\0y\0b"
      let nul_val: String = "p\0$1\0q"
      let nul_exp_s: String = "a\0p\0x\0y\0q\0x\0y\0b"
      let nul_exp_g: String = "a\0p\0x\0y\0q\0p\0x\0y\0q\0b"
      let ns =
        _ExpectReplace(
          h, r_nul.replace(nul_subj, nul_val), "nul str single" + tag')?
      h.assert_eq[String](nul_exp_s, consume ns, "nul str single" + tag')
      let ng =
        _ExpectReplace(
          h,
          r_nul.replace(nul_subj, nul_val where global = true),
          "nul str global" + tag')?
      h.assert_eq[String](nul_exp_g, consume ng, "nul str global" + tag')
      let nas =
        _ExpectReplaceBytes(
          h,
          r_nul.replace[Array[U8] iso](nul_subj, nul_val),
          "nul arr single" + tag')?
      h.assert_array_eq[U8](
        nul_exp_s.array(), consume nas, "nul arr single" + tag')
      let nag =
        _ExpectReplaceBytes(
          h,
          r_nul.replace[Array[U8] iso](nul_subj, nul_val where global = true),
          "nul arr global" + tag')?
      h.assert_array_eq[U8](
        nul_exp_g.array(), consume nag, "nul arr global" + tag')
      r_nul.dispose()
    end

class \nodoc\ iso _TestCrossMethodErrorProp is Property[(Array[U8] val, USize)]
  """
  Verifies that `has_match`, `apply`, `matches`, `split`, and single/global
  `replace` agree on outcomes and error categories across valid and invalid
  UTF-8 inputs and arbitrary offsets, and that JIT and interpreter agree.
  """
  fun name(): String => "regex/Regex/cross-method-error-prop"

  fun gen(): Generator[(Array[U8] val, USize)] =>
    let raw_bytes_gen =
      Generators.array_of[U8](
        Generators.u8(0, 255) where from = 0, to = 12)
        .map[Array[U8] val]({(arr: Array[U8]): Array[U8] val => arr.clone() })
    let valid_chunk_gen =
      Generators.frequency[String](
        [ (3, Generators.one_of[String](["a"; "b"; ","; "\0"]))
          (3, _UnicodeScalarGen()) ])
    let valid_bytes_gen =
      Generators.array_of[String](valid_chunk_gen where from = 0, to = 6)
        .map[Array[U8] val]({(parts: Array[String]): Array[U8] val =>
          let out = recover String end
          for p in parts.values() do
            out.append(p)
          end
          let s: String = consume out
          s.array()
        })
    let invalid_samples: Array[Array[U8] val] val =
      [ recover val [0xFF; 'a'] end
        recover val ['a'; 0xFF] end
        recover val [0x80; 'a'; 'b'] end
        recover val [0xC0; 0xAF; 'a'] end
        recover val ['a'; 0xE0; 0x80; 0xAF] end
        recover val [0xFF; 'x'; 'a'] end
        recover val [0xC2] end
        recover val [0xE2; 0x82] end
        recover val [0xF0; 0x9F; 0x98] end
        recover val ['a'; 0xED; 0xA0; 0x80] end
        recover val ['a'; 0xF4; 0x90; 0x80; 0x80] end ]
    let subj_gen =
      Generators.frequency[Array[U8] val](
        [ (4, valid_bytes_gen)
          (3, raw_bytes_gen)
          (3, Generators.one_of[Array[U8] val](invalid_samples)) ])
    subj_gen.flat_map[(Array[U8] val, USize)](
      {(subj: Array[U8] val): Generator[(Array[U8] val, USize)] =>
        let n = subj.size()
        let off_gen =
          Generators.frequency[USize](
            [ (2, Generators.unit[USize](0))
              (4, Generators.usize(0, n))
              (2, Generators.unit[USize](n))
              (2, Generators.unit[USize](n + 1))
              (1, Generators.usize(n + 1, n + 4)) ])
        off_gen.map[(Array[U8] val, USize)](
          {(off: USize): (Array[U8] val, USize) => (subj, off) })
      })

  fun _outcome_tag(
    r: Regex,
    s: String,
    off: USize,
    has_lookbehind: Bool)
    : String ?
  =>
    let a_tag: String =
      match \exhaustive\ r(s, off)
      | let m: Match =>
        m.dispose()
        "match"
      | RegexNoMatch => "none"
      | let err: RegexMatchError => _ErrorTag(err)
      end
    if off > s.size() then
      if a_tag != "invalid-offset" then
        return "contract-mismatch:off>size:" + a_tag
      end
    elseif _ValidUtf8(s) then
      if not _OnBoundary(s, off) then
        if a_tag != "invalid-offset" then
          return "contract-mismatch:mid-char:" + a_tag
        end
      elseif (a_tag != "match") and (a_tag != "none") then
        return "contract-mismatch:valid:" + a_tag
      end
    elseif (off < s.size()) and (not _ValidUtf8(s.substring(off.isize()))) then
      if (off == 0) or _OnBoundary(s, off) then
        if a_tag != "invalid-utf8" then
          return "contract-mismatch:invalid-tail-boundary:" + a_tag
        end
      elseif (a_tag != "invalid-utf8") and (a_tag != "invalid-offset") then
        return "contract-mismatch:invalid-tail:" + a_tag
      end
    elseif (not has_lookbehind) and (a_tag != "match") and (a_tag != "none")
    then
      return "contract-mismatch:valid-suffix:" + a_tag
    end
    let hm_tag: String =
      match \exhaustive\ r.has_match(s, off)
      | true => "match"
      | false => "none"
      | let err: RegexMatchError => _ErrorTag(err)
      end
    let it = r.matches(s, off)
    let it_tag: String =
      if not it.has_next() then
        "none"
      else
        match \exhaustive\ it.next()?
        | let m: Match =>
          m.dispose()
          var steps: USize = 1
          let max_steps = (2 * s.size()) + 2
          while it.has_next() do
            steps = steps + 1
            if steps > max_steps then
              return "iter-runaway"
            end
            match \exhaustive\ it.next()?
            | let m2: Match => m2.dispose()
            | let err2: RegexMatchError =>
              return "iter-late-err:" + _ErrorTag(err2)
            end
          end
          "match"
        | let err: RegexMatchError =>
          if it.has_next() then
            return "iter-not-done:" + _ErrorTag(err)
          end
          _ErrorTag(err)
        end
      end
    let rs_tag: String =
      match \exhaustive\ r.replace(s, "X", off)
      | let _: String iso => "match"
      | RegexNoMatch => "none"
      | let err: RegexReplaceError => _ErrorTag(err)
      end
    let rg_tag: String =
      match \exhaustive\ r.replace(s, "X", off where global = true)
      | let _: String iso => "match"
      | RegexNoMatch => "none"
      | let err: RegexReplaceError => _ErrorTag(err)
      end
    let ts_tag: String =
      match \exhaustive\ r.replace(s, "[$0]", off)
      | let _: String iso => "match"
      | RegexNoMatch => "none"
      | let err: RegexReplaceError => _ErrorTag(err)
      end
    let tg_tag: String =
      match \exhaustive\ r.replace(s, "[$0]", off where global = true)
      | let _: String iso => "match"
      | RegexNoMatch => "none"
      | let err: RegexReplaceError => _ErrorTag(err)
      end
    if (hm_tag != a_tag) or (it_tag != a_tag) or (rs_tag != a_tag) or
      (rg_tag != a_tag) or (ts_tag != a_tag) or (tg_tag != a_tag)
    then
      return "mismatch:" + a_tag + "/" + hm_tag + "/" + it_tag + "/" +
        rs_tag + "/" + rg_tag + "/" + ts_tag + "/" + tg_tag
    end
    let bad_rep_exp: String =
      if a_tag == "match" then "invalid-replacement" else a_tag end
    let brs_tag: String =
      match \exhaustive\ r.replace(s, "${bad", off)
      | let _: String iso => "match"
      | RegexNoMatch => "none"
      | let err: RegexReplaceError => _ErrorTag(err)
      end
    let brg_tag: String =
      match \exhaustive\ r.replace(s, "${bad", off where global = true)
      | let _: String iso => "match"
      | RegexNoMatch => "none"
      | let err: RegexReplaceError => _ErrorTag(err)
      end
    let bad_lit: Array[U8] val = recover val [as U8: 0xFF] end
    let bls_tag: String =
      match \exhaustive\ r.replace(s, bad_lit, off)
      | let _: String iso => "match"
      | RegexNoMatch => "none"
      | let err: RegexReplaceError => _ErrorTag(err)
      end
    let blg_tag: String =
      match \exhaustive\ r.replace(s, bad_lit, off where global = true)
      | let _: String iso => "match"
      | RegexNoMatch => "none"
      | let err: RegexReplaceError => _ErrorTag(err)
      end
    if (brs_tag != bad_rep_exp) or (brg_tag != bad_rep_exp) or
      (bls_tag != bad_rep_exp) or (blg_tag != bad_rep_exp)
    then
      return "mismatch:bad-rep:" + bad_rep_exp + "/" + brs_tag + "/" + brg_tag +
        "/" + bls_tag + "/" + blg_tag
    end
    let sp_tag: String =
      match \exhaustive\ r.split(s, off)
      | let parts: Array[String] iso =>
        if (off == s.size()) and (parts.size() != 0) then
          "split-nonempty-at-size"
        else
          "ok"
        end
      | let err: RegexMatchError => _ErrorTag(err)
      end
    let sp_expected: String =
      if off > s.size() then
        a_tag
      elseif off == s.size() then
        "ok"
      elseif (a_tag == "match") or (a_tag == "none") then
        "ok"
      else
        a_tag
      end
    if sp_tag != sp_expected then
      return "split-mismatch:" + sp_tag + "!=" + sp_expected
    end
    a_tag

  fun ref property(arg1: (Array[U8] val, USize), h: PropertyHelper) ? =>
    (let bytes, let off) = arg1
    let s: String = String.from_array(bytes)
    let cases: Array[(String, Bool)] val =
      [("a", false); ("(?<=.)a", true); ("a*", false)]
    for (pat, has_lb) in cases.values() do
      let r_jit = Regex(pat, true)?
      let r_int = Regex(pat, false)?
      _CheckJit(h, r_jit, true)
      _CheckJit(h, r_int, false)
      let t_jit = _outcome_tag(r_jit, s, off, has_lb)?
      let t_int = _outcome_tag(r_int, s, off, has_lb)?
      r_jit.dispose()
      r_int.dispose()
      for prefix in
        [ "mismatch:"; "split-mismatch:"; "iter-not-done"; "iter-runaway"
          "iter-late-err:"; "contract-mismatch:" ].values()
      do
        h.assert_false(t_jit.at(prefix), pat + " jit " + t_jit)
        h.assert_false(t_int.at(prefix), pat + " int " + t_int)
      end
      h.assert_eq[String](t_jit, t_int, pat + " jit vs int off=" + off.string())
    end

class \nodoc\ iso _TestMatchIteratorLazyAndDisposal is UnitTest
  """
  Verifies `MatchIterator` lazy construction, idempotent `has_next()`,
  fail-closed disposal transitions, direct `next()?` usage, termination after
  an empty match at the end of the subject, and `Array[U8] val` subjects with
  non-zero offsets.
  """
  fun name(): String => "regex/MatchIterator/lazy-and-disposal"

  fun apply(h: TestHelper) ? =>
    let alloc_fn =
      @{(size: USize, data: _AllocCounter ref): Pointer[U8] =>
        data.allocs = data.allocs + 1
        @malloc(size)
      }
    let free_fn =
      @{(ptr: Pointer[U8], data: _AllocCounter ref) =>
        if not ptr.is_null() then
          data.frees = data.frees + 1
          @free(ptr)
        end
      }
    let stats: _AllocCounter ref = _AllocCounter
    let gctx = @pcre2_general_context_create_8(alloc_fn, free_fn, stats)
    h.assert_false(gctx.is_null(), "general context created")
    let cctx = @pcre2_compile_context_create_8(gctx)
    h.assert_false(cctx.is_null(), "compile context created")

    var ok = true
    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()
      try
        let r_lazy = Regex._create_with_ccontext("a", jit, cctx)?
        try
          _CheckJit(h, r_lazy, jit)
          stats.reset()
          let it_lazy = r_lazy.matches("aba")
          h.assert_true(it_lazy._is_pending(), "lazy pending" + tag')
          h.assert_eq[USize](0, stats.allocs, "lazy 0 allocs" + tag')
          h.assert_eq[USize](0, stats.frees, "lazy 0 frees" + tag')

          h.assert_true(it_lazy.has_next(), "lazy has_next 1" + tag')
          let after_first = stats.allocs
          h.assert_true(after_first > 0, "lazy fetched" + tag')
          h.assert_true(it_lazy.has_next(), "lazy has_next 2" + tag')
          h.assert_eq[USize](after_first, stats.allocs, "idempotent" + tag')

          let m1 = _ExpectIterMatch(h, it_lazy.next()?, "lazy m1" + tag')?
          h.assert_eq[USize](0, m1.start_pos(), "lazy m1 pos" + tag')
          m1.dispose()
          h.assert_true(it_lazy._is_pending(), "lazy pending after m1" + tag')
          h.assert_eq[USize](
            after_first, stats.allocs, "no prefetch in next" + tag')

          let m2 = _ExpectIterMatch(h, it_lazy.next()?, "lazy m2" + tag')?
          h.assert_eq[USize](2, m2.start_pos(), "lazy m2 pos" + tag')
          m2.dispose()
          try
            it_lazy.next()?
            h.fail("direct next done" + tag')
          end
          h.assert_true(it_lazy._is_done(), "lazy done" + tag')
          h.assert_false(it_lazy.has_next(), "done has_next 1" + tag')
          h.assert_false(it_lazy.has_next(), "done has_next 2" + tag')
          h.assert_eq[USize](stats.allocs, stats.frees, "lazy freed" + tag')
        else
          ok = false
        end
        r_lazy.dispose()

        let r_d1 = Regex("a", jit)?
        _CheckJit(h, r_d1, jit)
        let it_d1 = r_d1.matches("aa")
        h.assert_true(it_d1._is_pending(), "d1 pending" + tag')
        r_d1.dispose()
        h.assert_true(it_d1.has_next(), "d1 has_next 1" + tag')
        h.assert_true(it_d1.has_next(), "d1 has_next 2" + tag')
        h.assert_true(it_d1.next()? is RegexDisposed, "d1 disposed" + tag')
        h.assert_false(it_d1.has_next(), "d1 done" + tag')
        try
          it_d1.next()?
          h.fail("d1 next raises" + tag')
        end

        let r_d1_dir = Regex("a", jit)?
        _CheckJit(h, r_d1_dir, jit)
        let it_d1_dir = r_d1_dir.matches("aa")
        h.assert_true(it_d1_dir._is_pending(), "d1_dir pending" + tag')
        r_d1_dir.dispose()
        h.assert_true(
          it_d1_dir.next()? is RegexDisposed, "d1_dir direct next" + tag')
        h.assert_false(it_d1_dir.has_next(), "d1_dir done" + tag')

        stats.reset()
        let r_d2 = Regex._create_with_ccontext("a", jit, cctx)?
        _CheckJit(h, r_d2, jit)
        let it_d2 = r_d2.matches("aa")
        h.assert_true(it_d2.has_next(), "d2 cached match" + tag')
        h.assert_true(stats.allocs > stats.frees, "d2 holds match" + tag')
        let frees_before_dispose = stats.frees
        r_d2.dispose()
        let frees_after_regex = stats.frees
        h.assert_true(
          frees_after_regex > frees_before_dispose, "d2 regex freed" + tag')
        h.assert_true(stats.allocs > stats.frees, "d2 match still held" + tag')
        h.assert_true(it_d2.has_next(), "d2 still has_next" + tag')
        h.assert_eq[USize](
          stats.allocs, stats.frees, "d2 freed cached match" + tag')
        h.assert_true(it_d2.has_next(), "d2 idempotent disposed" + tag')
        h.assert_true(it_d2.next()? is RegexDisposed, "d2 yields err" + tag')
        h.assert_false(it_d2.has_next(), "d2 exhausted" + tag')

        stats.reset()
        let r_d2_dir = Regex._create_with_ccontext("a", jit, cctx)?
        _CheckJit(h, r_d2_dir, jit)
        let it_d2_dir = r_d2_dir.matches("aa")
        h.assert_true(it_d2_dir.has_next(), "d2_dir cached match" + tag')
        r_d2_dir.dispose()
        h.assert_true(
          stats.allocs > stats.frees, "d2_dir match held before next" + tag')
        h.assert_true(
          it_d2_dir.next()? is RegexDisposed, "d2_dir direct next" + tag')
        h.assert_eq[USize](
          stats.allocs, stats.frees, "d2_dir freed cached match" + tag')
        h.assert_false(it_d2_dir.has_next(), "d2_dir exhausted" + tag')

        let r_mid1 = Regex("a", jit)?
        _CheckJit(h, r_mid1, jit)
        let it_mid1 = r_mid1.matches("aa")
        let mm1 = _ExpectIterMatch(h, it_mid1.next()?, "mid1 m1" + tag')?
        mm1.dispose()
        h.assert_true(it_mid1._is_pending(), "mid1 pending" + tag')
        r_mid1.dispose()
        h.assert_true(it_mid1.has_next(), "mid1 has_next" + tag')
        h.assert_true(it_mid1.next()? is RegexDisposed, "mid1 disposed" + tag')
        h.assert_false(it_mid1.has_next(), "mid1 done" + tag')

        let r_mid2 = Regex("a", jit)?
        _CheckJit(h, r_mid2, jit)
        let it_mid2 = r_mid2.matches("aa")
        let mm2 = _ExpectIterMatch(h, it_mid2.next()?, "mid2 m1" + tag')?
        mm2.dispose()
        h.assert_true(it_mid2._is_pending(), "mid2 pending" + tag')
        r_mid2.dispose()
        h.assert_true(
          it_mid2.next()? is RegexDisposed, "mid2 direct disposed" + tag')
        h.assert_false(it_mid2.has_next(), "mid2 done" + tag')

        let r_d3 = Regex("a", jit)?
        _CheckJit(h, r_d3, jit)
        let it_d3 = r_d3.matches("ab", 5)
        h.assert_true(it_d3.has_next(), "d3 caches offset err" + tag')
        h.assert_true(it_d3.has_next(), "d3 idempotent err" + tag')
        r_d3.dispose()
        h.assert_true(it_d3.has_next(), "d3 still has cached err" + tag')
        h.assert_true(
          it_d3.next()? is RegexInvalidOffset, "d3 yields cached err" + tag')
        h.assert_false(it_d3.has_next(), "d3 done after err" + tag')

        let r_d4 = Regex("a", jit)?
        _CheckJit(h, r_d4, jit)
        let it_err_done = r_d4.matches("ab", 5)
        h.assert_true(
          it_err_done.next()? is RegexInvalidOffset, "d4 direct err" + tag')
        h.assert_false(it_err_done.has_next(), "d4 err done" + tag')

        let it_norm_done = r_d4.matches("b")
        h.assert_false(it_norm_done.has_next(), "d4 norm done" + tag')
        r_d4.dispose()
        h.assert_false(it_err_done.has_next(), "d4 err stays done" + tag')
        h.assert_false(it_norm_done.has_next(), "d4 norm stays done" + tag')

        let r_end = Regex("", jit)?
        _CheckJit(h, r_end, jit)
        let it_end = r_end.matches("a", 1)
        let m_end = _ExpectIterMatch(h, it_end.next()?, "end match" + tag')?
        h.assert_eq[USize](1, m_end.start_pos(), "end match start" + tag')
        h.assert_eq[USize](1, m_end.end_pos_exclusive(), "end match end" + tag')
        m_end.dispose()
        h.assert_true(it_end._is_done(), "end straight to done" + tag')
        r_end.dispose()
        h.assert_false(it_end.has_next(), "end done ignores dispose" + tag')

        let r_bytes = Regex("\\d+", jit)?
        _CheckJit(h, r_bytes, jit)
        let subj_bytes: Array[U8] val = "11-22-33".array()
        let it_bytes = r_bytes.matches(subj_bytes, 3)
        let got = Array[String]
        for item in it_bytes do
          match \exhaustive\ item
          | let m: Match =>
            got.push(m(0)?)
            m.dispose()
          | let err: RegexMatchError =>
            h.fail("unexpected byte iter " + _ErrorTag(err) + tag')
          end
        end
        h.assert_array_eq[String](["22"; "33"], got, "bytes offset" + tag')
        r_bytes.dispose()
      else
        ok = false
      end
    end

    @pcre2_compile_context_free_8(cctx)
    @pcre2_general_context_free_8(gctx)
    if not ok then
      error
    end

class \nodoc\ iso _TestMatchFindNul is UnitTest
  fun name(): String => "regex/Match.find/nul"

  fun _assert_find_error(
    h: TestHelper,
    m: Match box,
    capture_name: String,
    msg: String)
  =>
    h.assert_error({() ? => m.find(capture_name)? }, msg)

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      let named = Regex("(?<foo>abc)", jit)?
      _CheckJit(h, named, jit)
      let m = _ExpectMatch(h, named("abc"), "named" + tag')?
      try
        h.assert_eq[String]("abc", m.find("foo")?, "exact" + tag')

        let sliced = "foo-bar".trim(0, 3)
        h.assert_false(sliced.is_null_terminated(), "sliced not nul" + tag')
        h.assert_eq[String]("abc", m.find(sliced)?, "sliced" + tag')

        let before_nul = "foo\0bar".trim(0, 3)
        h.assert_eq[String]("abc", m.find(before_nul)?, "before nul" + tag')

        let with_nul_slice = "foo\0bar".trim(0, 4)
        h.assert_false(
          with_nul_slice.is_null_terminated(),
          "nul slice not null-terminated" + tag')
        _assert_find_error(h, m, with_nul_slice, "nul slice" + tag')
        _assert_find_error(h, m, "foo\0", "trailing nul" + tag')
        _assert_find_error(h, m, "foo\0bar", "embedded nul" + tag')
      else
        error
      then
        m.dispose()
      end

      let dup = Regex("(?J)(?<x>a)|(?<x>b)", jit)?
      _CheckJit(h, dup, jit)
      for subj in ["a"; "b"].values() do
        let dm = _ExpectMatch(h, dup(subj), "dup " + subj + tag')?
        try
          h.assert_eq[String](subj, dm.find("x")?, "dup exact " + subj + tag')
          _assert_find_error(h, dm, "x\0", "dup trailing nul " + subj + tag')
          _assert_find_error(
            h, dm, "x\0extra", "dup embedded nul " + subj + tag')
        else
          error
        then
          dm.dispose()
        end
      end
    end

class \nodoc\ iso _TestMatchArrayU8 is UnitTest
  fun name(): String => "regex/Match/array-u8"

  fun _assert_apply_arr_err(
    h: TestHelper,
    m: Match box,
    idx: U32,
    msg: String)
  =>
    h.assert_error({() ? => m.apply[Array[U8] iso](idx)? }, msg)

  fun _assert_find_arr_err(
    h: TestHelper,
    m: Match box,
    capture_name: String,
    msg: String)
  =>
    h.assert_error({() ? => m.find[Array[U8] iso](capture_name)? }, msg)

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      let r_word = Regex("(?<word>hello)", jit)?
      _CheckJit(h, r_word, jit)
      let m_word = _ExpectMatch(h, r_word("hello"), "word" + tag')?
      try
        let a0: Array[U8] val = m_word.apply[Array[U8] iso](0)?
        let a1: Array[U8] val = m_word.apply[Array[U8] iso](1)?
        let af: Array[U8] val = m_word.find[Array[U8] iso]("word")?
        h.assert_array_eq[U8]("hello".array(), a0, "apply(0)" + tag')
        h.assert_array_eq[U8]("hello".array(), a1, "apply(1)" + tag')
        h.assert_array_eq[U8]("hello".array(), af, "find(word)" + tag')
        h.assert_eq[String]("hello", m_word(0)?, "str apply(0)" + tag')
        h.assert_eq[String]("hello", m_word.find("word")?, "str find" + tag')
      else
        error
      then
        m_word.dispose()
      end

      let subj_arr: Array[U8] val = "xxhelloyy".array()
      let m_subj = _ExpectMatch(h, r_word(subj_arr), "arr subj" + tag')?
      try
        let a1: Array[U8] val = m_subj.apply[Array[U8] iso](1)?
        let af: Array[U8] val = m_subj.find[Array[U8] iso]("word")?
        h.assert_array_eq[U8]("hello".array(), a1, "arr subj apply" + tag')
        h.assert_array_eq[U8]("hello".array(), af, "arr subj find" + tag')
      else
        error
      then
        m_subj.dispose()
      end

      let r_empty = Regex("(?<empty>a*)", jit)?
      _CheckJit(h, r_empty, jit)
      let m_empty = _ExpectMatch(h, r_empty(""), "empty" + tag')?
      try
        let a0: Array[U8] val = m_empty.apply[Array[U8] iso](0)?
        let a1: Array[U8] val = m_empty.apply[Array[U8] iso](1)?
        let af: Array[U8] val = m_empty.find[Array[U8] iso]("empty")?
        h.assert_eq[USize](0, a0.size(), "empty apply(0)" + tag')
        h.assert_eq[USize](0, a1.size(), "empty apply(1)" + tag')
        h.assert_eq[USize](0, af.size(), "empty find" + tag')
        h.assert_eq[String]("", m_empty(1)?, "empty str apply" + tag')
        h.assert_eq[String]("", m_empty.find("empty")?, "empty str find" + tag')
      else
        error
      then
        m_empty.dispose()
      end

      let r_bin = Regex("(?<nul>a\\0b)-(?<utf8>\u00E9\u2603)", jit)?
      _CheckJit(h, r_bin, jit)
      let bin_subj: String = "a\0b-\u00E9\u2603"
      let m_bin = _ExpectMatch(h, r_bin(bin_subj), "bin" + tag')?
      try
        let a_nul: Array[U8] val = m_bin.apply[Array[U8] iso](1)?
        let f_nul: Array[U8] val = m_bin.find[Array[U8] iso]("nul")?
        let s_apply_nul: String = m_bin(1)?
        let s_nul: String = m_bin.find("nul")?
        h.assert_array_eq[U8]("a\0b".array(), a_nul, "nul apply" + tag')
        h.assert_array_eq[U8]("a\0b".array(), f_nul, "nul find" + tag')
        h.assert_eq[String]("a\0b", s_apply_nul, "nul str apply" + tag')
        h.assert_true(
          s_apply_nul.is_null_terminated(), "nul str apply term" + tag')
        h.assert_eq[String]("a\0b", s_nul, "nul str find" + tag')
        h.assert_true(s_nul.is_null_terminated(), "nul str find term" + tag')

        let a_u8: Array[U8] val = m_bin.apply[Array[U8] iso](2)?
        let f_u8: Array[U8] val = m_bin.find[Array[U8] iso]("utf8")?
        h.assert_array_eq[U8]("\u00E9\u2603".array(), a_u8, "utf8 apply" + tag')
        h.assert_array_eq[U8]("\u00E9\u2603".array(), f_u8, "utf8 find" + tag')
      else
        error
      then
        m_bin.dispose()
      end

      // 31+NUL fits in 32 bytes; 32+NUL spills to 64; 100 exceeds both.
      let r_long = Regex("(?<long>x+)", jit)?
      _CheckJit(h, r_long, jit)
      for n in [USize(31); USize(32); USize(100)].values() do
        let payload: String = "x" * n
        let m_long = _ExpectMatch(h, r_long(payload), "long" + tag')?
        try
          let al: Array[U8] val = m_long.apply[Array[U8] iso](1)?
          let fl: Array[U8] val = m_long.find[Array[U8] iso]("long")?
          let sl_apply: String = m_long(1)?
          let sl_find: String = m_long.find("long")?
          h.assert_array_eq[U8](
            payload.array(), al, "long apply " + n.string() + tag')
          h.assert_array_eq[U8](
            payload.array(), fl, "long find " + n.string() + tag')
          h.assert_eq[String](
            payload, sl_apply, "long str apply " + n.string() + tag')
          h.assert_true(
            sl_apply.is_null_terminated(),
            "long str apply term " + n.string() + tag')
          h.assert_eq[String](
            payload, sl_find, "long str find " + n.string() + tag')
          h.assert_true(
            sl_find.is_null_terminated(),
            "long str find term " + n.string() + tag')
          if n == 31 then
            let grown: Array[U8] ref = m_long.apply[Array[U8] iso](1)?
            grown.push('!')
            grown.push('?')
            let exp: String = payload + "!?"
            h.assert_array_eq[U8](exp.array(), grown, "grown 31->33" + tag')
          end
        else
          error
        then
          m_long.dispose()
        end
      end

      let r_opt = Regex("(?<opt>z)?hello", jit)?
      _CheckJit(h, r_opt, jit)
      let m_opt = _ExpectMatch(h, r_opt("hello"), "opt" + tag')?
      _assert_apply_arr_err(h, m_opt, 1, "opt apply" + tag')
      _assert_find_arr_err(h, m_opt, "opt", "opt find" + tag')
      m_opt.dispose()
    end

class \nodoc\ iso _TestOvectorBounds is UnitTest
  fun name(): String => "regex/_Ovector.bounds"

  fun _assert_bounds(
    h: TestHelper,
    r: Regex box,
    m: Pointer[_Match] tag,
    subject: String,
    offset: USize,
    exp_start: USize,
    exp_end: USize,
    msg: String)
  =>
    let rc = r._match_into(m, subject, offset, 0)
    if h.assert_true(rc > 0, msg + " rc") then
      (let s, let e) = _Ovector.bounds(m)
      h.assert_eq[USize](exp_start, s, msg + " start")
      h.assert_eq[USize](exp_end, e, msg + " end")
    end

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()
      let m = @pcre2_match_data_create_8(1, Pointer[U8])
      if m.is_null() then
        h.fail("match data alloc failed" + tag')
        error
      end

      try
        let r_bcd = Regex("bcd", jit)?
        _CheckJit(h, r_bcd, jit)
        _assert_bounds(h, r_bcd, m, "abcdef", 0, 1, 4, "first" + tag')
        _assert_bounds(h, r_bcd, m, "xxbcdyy", 0, 2, 5, "reuse same" + tag')

        let r_z = Regex("z+", jit)?
        _CheckJit(h, r_z, jit)
        _assert_bounds(h, r_z, m, "abzzzz", 0, 2, 6, "reuse other 1" + tag')
        _assert_bounds(h, r_z, m, "zzzz", 0, 0, 4, "reuse other 2" + tag')

        let r_empty = Regex("a*", jit)?
        _CheckJit(h, r_empty, jit)
        _assert_bounds(h, r_empty, m, "bbb", 0, 0, 0, "empty 0" + tag')
        _assert_bounds(h, r_empty, m, "bbb", 3, 3, 3, "empty 3" + tag')

        let r_bsk = Regex._create_allow_lookaround_bsk("(?=ab\\K)", jit)?
        _CheckJit(h, r_bsk, jit)
        _assert_bounds(h, r_bsk, m, "ab", 0, 2, 0, "inverted bsk" + tag')
      else
        error
      then
        @pcre2_match_data_free_8(m)
      end
    end

class \nodoc\ iso _TestScanReplacementMatchesPCRE2Prop
  is Property[Array[U8] val]
  """
  `_ScanReplacement` agrees with PCRE2 on replacement UTF-8 validation and
  literal bytes across generated valid UTF-8, invalid UTF-8, `$`, and arbitrary
  byte sequences, for both `Array[U8]` and `String`.
  """
  fun name(): String => "regex/_ScanReplacement/matches-pcre2"

  fun gen(): Generator[Array[U8] val] =>
    let raw_byte_gen =
      Generators.frequency[U8](
        [ (1, Generators.unit[U8](0))
          (2, Generators.unit[U8]('$'))
          (3, Generators.u8(1, 0x7F))
          (4, Generators.u8(0x80, 0xBF))
          (2, Generators.u8(0xC2, 0xDF))
          (2, Generators.u8(0xE0, 0xEF))
          (2, Generators.u8(0xF0, 0xF4))
          (2, Generators.one_of[U8]([0xC0; 0xC1]))
          (2, Generators.u8(0xF5, 0xFF)) ])
    let raw_bytes_gen =
      Generators.array_of[U8](raw_byte_gen where from = 0, to = 16)
        .map[Array[U8] val]({(arr: Array[U8]): Array[U8] val => arr.clone() })
    let non_dollar_ascii_gen =
      Generators.frequency[U8](
        [ (1, Generators.u8(0, 0x23))
          (3, Generators.u8(0x25, 0x7F)) ])
        .map[String]({(b: U8): String =>
          String.from_array(recover val [b] end)
        })
    let lit_chunk_gen =
      Generators.frequency[String](
        [ (3, non_dollar_ascii_gen)
          (3, _UnicodeScalarGen()) ])
    let valid_lit_gen =
      Generators.array_of[String](lit_chunk_gen where from = 0, to = 8)
        .map[Array[U8] val]({(parts: Array[String]): Array[U8] val =>
          let out = recover String end
          for p in parts.values() do
            out.append(p)
          end
          let s: String = consume out
          s.array()
        })
    let tpl_chunk_gen =
      Generators.frequency[String](
        [ (2, Generators.one_of[String](["$0"; "$1"; "$$"; "${a}"; "${bad"]))
          (2, lit_chunk_gen) ])
    let valid_tpl_gen =
      Generators.array_of[String](tpl_chunk_gen where from = 1, to = 6)
        .map[Array[U8] val]({(parts: Array[String]): Array[U8] val =>
          let out = recover String end
          for p in parts.values() do
            out.append(p)
          end
          let s: String = consume out
          s.array()
        })
    let edge_samples: Array[Array[U8] val] val =
      [ recover val [0xC0; 0x80] end
        recover val [0xC1; 0xBF] end
        recover val [0xE0; 0x9F; 0xBF] end
        recover val [0xED; 0xA0; 0x80] end
        recover val [0xED; 0xBF; 0xBF] end
        recover val [0xEF; 0xBF; 0xBE] end
        recover val [0xEF; 0xBF; 0xBF] end
        recover val [0xF0; 0x8F; 0xBF; 0xBF] end
        recover val [0xF4; 0x8F; 0xBF; 0xBF] end
        recover val [0xF4; 0x90; 0x80; 0x80] end
        recover val [0xF5; 0x80; 0x80; 0x80] end
        recover val [0x80] end
        recover val [0xC2] end
        recover val [0xE2; 0x82] end
        recover val [0xF0; 0x90; 0x80] end
        recover val [0xFF; '$'; '0'] end
        recover val [0xC2; '$'; '0'] end
        recover val ['$'; '0'; 0xFF] end
        recover val ['a'; 0xE0; 0x80; 0x80; '$'; '0'] end ]
    Generators.frequency[Array[U8] val](
      [ (3, valid_lit_gen)
        (2, valid_tpl_gen)
        (3, raw_bytes_gen)
        (2, Generators.one_of[Array[U8] val](edge_samples)) ])

  fun property(sample: Array[U8] val, h: PropertyHelper) ? =>
    let kind_arr = _ScanReplacement(sample)
    let kind_str = _ScanReplacement(String.from_array(sample))
    h.assert_true(kind_arr is kind_str, "Array[U8] and String scan agree")

    let code = _Compile("a", 0)
    if code.is_null() then
      h.fail("oracle compile failed")
      error
    end
    let m = @pcre2_match_data_create_from_pattern_8(code, Pointer[U8])
    if m.is_null() then
      @pcre2_code_free_8(code)
      h.fail("oracle match data alloc failed")
      error
    end

    try
      let subj = "a"
      (let mrc, let used_opts) =
        _PCRE2Match.match_into(code, m, subj.cpointer(), subj.size(), 0, 0)
      h.assert_true(mrc > 0, "oracle match failed")

      let rep_buf = String(63)
      match \exhaustive\ kind_arr
      | _ReplacementLiteral =>
        var has_dollar = false
        for b in sample.values() do
          if b == '$' then has_dollar = true end
        end
        h.assert_false(has_dollar, "literal contains '$'")
        let rc =
          _PCRE2Match.expand_replacement(
            code,
            m,
            subj.cpointer(),
            subj.size(),
            0,
            used_opts,
            _NonNullPtr(sample),
            sample.size(),
            rep_buf)
        h.assert_true(rc > 0, "PCRE2 rejected _ReplacementLiteral")
        let actual_lit: String = rep_buf.clone()
        h.assert_array_eq[U8](
          sample, actual_lit.array(), "PCRE2 literal bytes differ")
      | _ReplacementInvalidUtf8 =>
        let rc =
          _PCRE2Match.expand_replacement(
            code,
            m,
            subj.cpointer(),
            subj.size(),
            0,
            used_opts,
            _NonNullPtr(sample),
            sample.size(),
            rep_buf)
        let is_utf8_err =
          (rc <= _PCRE2.err_utf8_err1()) and (rc >= _PCRE2.err_utf8_err21())
        h.assert_true(
          is_utf8_err,
          "expected PCRE2 UTF-8 error for _ReplacementInvalidUtf8, got " +
            rc.string())
        h.assert_true(
          _ClassifyReplaceError(rc) is RegexInvalidReplacement,
          "classified as RegexInvalidReplacement")
      | _ReplacementTemplate =>
        var dollar_idx: (USize | None) = None
        var i: USize = 0
        while i < sample.size() do
          if sample(i)? == '$' then
            dollar_idx = i
            break
          end
          i = i + 1
        end
        match \exhaustive\ dollar_idx
        | let idx: USize =>
          let prefix: Array[U8] val = sample.trim(0, idx)
          let rc =
            _PCRE2Match.expand_replacement(
              code,
              m,
              subj.cpointer(),
              subj.size(),
              0,
              used_opts,
              _NonNullPtr(prefix),
              prefix.size(),
              rep_buf)
          h.assert_true(rc > 0, "prefix before first '$' not valid UTF-8")
          let actual_pre: String = rep_buf.clone()
          h.assert_array_eq[U8](
            prefix, actual_pre.array(), "prefix bytes before first '$'")
        | None =>
          h.fail("_ReplacementTemplate without '$'")
        end
      end
    else
      error
    then
      @pcre2_match_data_free_8(m)
      @pcre2_code_free_8(code)
    end

class \nodoc\ iso _TestScanReplacementEdgeCases is UnitTest
  """
  Explicit RFC 3629 UTF-8 and `$` boundary cases for `_ScanReplacement` on both
  `Array[U8]` and `String`.
  """
  fun name(): String => "regex/_ScanReplacement/edge-cases"

  fun _assert_kind(
    h: TestHelper,
    bytes: Array[U8] val,
    expected: _ReplacementKind,
    msg: String)
  =>
    h.assert_true(_ScanReplacement(bytes) is expected, msg + " (Array)")
    h.assert_true(
      _ScanReplacement(String.from_array(bytes)) is expected,
      msg + " (String)")

  fun apply(h: TestHelper) =>
    _assert_kind(h, recover val Array[U8] end, _ReplacementLiteral, "empty")
    var ascii_b: U8 = 0
    while ascii_b < 0x80 do
      let b = ascii_b
      if b != '$' then
        _assert_kind(
          h,
          recover val [b] end,
          _ReplacementLiteral,
          "ascii " + b.string())
      end
      ascii_b = ascii_b + 1
    end
    _assert_kind(h, "\\&{}%".array(), _ReplacementLiteral, "non-$ punct")
    _assert_kind(h, recover val [0xC2; 0x80] end, _ReplacementLiteral, "U+0080")
    _assert_kind(h, recover val [0xDF; 0xBF] end, _ReplacementLiteral, "U+07FF")
    _assert_kind(
      h, recover val [0xE0; 0xA0; 0x80] end, _ReplacementLiteral, "U+0800")
    _assert_kind(
      h, recover val [0xED; 0x9F; 0xBF] end, _ReplacementLiteral, "U+D7FF")
    _assert_kind(
      h, recover val [0xEE; 0x80; 0x80] end, _ReplacementLiteral, "U+E000")
    _assert_kind(
      h, recover val [0xEF; 0xB7; 0x90] end, _ReplacementLiteral, "U+FDD0")
    _assert_kind(
      h, recover val [0xEF; 0xBF; 0xBE] end, _ReplacementLiteral, "U+FFFE")
    _assert_kind(
      h, recover val [0xEF; 0xBF; 0xBF] end, _ReplacementLiteral, "U+FFFF")
    _assert_kind(
      h,
      recover val [0xEF; 0xBC; 0x84] end,
      _ReplacementLiteral,
      "fullwidth $ U+FF04")
    _assert_kind(
      h,
      recover val [0xF0; 0x90; 0x80; 0x80] end,
      _ReplacementLiteral,
      "U+10000")
    _assert_kind(
      h,
      recover val [0xF1; 0x80; 0x80; 0x80] end,
      _ReplacementLiteral,
      "U+40000")
    _assert_kind(
      h,
      recover val [0xF3; 0xBF; 0xBF; 0xBF] end,
      _ReplacementLiteral,
      "U+FFFFF")
    _assert_kind(
      h,
      recover val [0xF4; 0x8F; 0xBF; 0xBF] end,
      _ReplacementLiteral,
      "U+10FFFF")
    _assert_kind(h, "é€😀a".array(), _ReplacementLiteral, "multi-cp valid")

    _assert_kind(
      h, recover val [0x80] end, _ReplacementInvalidUtf8, "lone cont 80")
    _assert_kind(
      h, recover val [0xBF] end, _ReplacementInvalidUtf8, "lone cont BF")
    _assert_kind(
      h, recover val [0xC0; 0x80] end, _ReplacementInvalidUtf8, "overlong C0")
    _assert_kind(
      h, recover val [0xC1; 0xBF] end, _ReplacementInvalidUtf8, "overlong C1")
    _assert_kind(h, recover val [0xC2] end, _ReplacementInvalidUtf8, "trunc 2b")
    _assert_kind(
      h, recover val [0xC2; 0x7F] end, _ReplacementInvalidUtf8, "bad 2b cont")
    _assert_kind(
      h,
      recover val [0xC2; 0xC0] end,
      _ReplacementInvalidUtf8,
      "bad 2b cont high")
    _assert_kind(
      h,
      recover val [0xE0; 0x9F; 0xBF] end,
      _ReplacementInvalidUtf8,
      "overlong 3b")
    _assert_kind(
      h,
      recover val [0xE2; 0x7F; 0x80] end,
      _ReplacementInvalidUtf8,
      "bad 3b cont b1 low")
    _assert_kind(
      h,
      recover val [0xE2; 0xC0; 0x80] end,
      _ReplacementInvalidUtf8,
      "bad 3b cont b1 high")
    _assert_kind(
      h,
      recover val [0xE2; 0x82; 0x7F] end,
      _ReplacementInvalidUtf8,
      "bad 3b cont b2 low")
    _assert_kind(
      h,
      recover val [0xE2; 0x82; 0xC0] end,
      _ReplacementInvalidUtf8,
      "bad 3b cont b2 high")
    _assert_kind(
      h,
      recover val [0xED; 0xA0; 0x80] end,
      _ReplacementInvalidUtf8,
      "surrogate D800")
    _assert_kind(
      h,
      recover val [0xED; 0xBF; 0xBF] end,
      _ReplacementInvalidUtf8,
      "surrogate DFFF")
    _assert_kind(
      h, recover val [0xE2] end, _ReplacementInvalidUtf8, "trunc 3b 1")
    _assert_kind(
      h, recover val [0xE2; 0x82] end, _ReplacementInvalidUtf8, "trunc 3b 2")
    _assert_kind(
      h,
      recover val [0xF0; 0x8F; 0xBF; 0xBF] end,
      _ReplacementInvalidUtf8,
      "overlong 4b")
    _assert_kind(
      h,
      recover val [0xF1; 0x7F; 0x80; 0x80] end,
      _ReplacementInvalidUtf8,
      "bad 4b cont b1 low")
    _assert_kind(
      h,
      recover val [0xF1; 0xC0; 0x80; 0x80] end,
      _ReplacementInvalidUtf8,
      "bad 4b cont b1 high")
    _assert_kind(
      h,
      recover val [0xF1; 0x80; 0x7F; 0x80] end,
      _ReplacementInvalidUtf8,
      "bad 4b cont b2 low")
    _assert_kind(
      h,
      recover val [0xF1; 0x80; 0xC0; 0x80] end,
      _ReplacementInvalidUtf8,
      "bad 4b cont b2 high")
    _assert_kind(
      h,
      recover val [0xF1; 0x80; 0x80; 0x7F] end,
      _ReplacementInvalidUtf8,
      "bad 4b cont b3 low")
    _assert_kind(
      h,
      recover val [0xF1; 0x80; 0x80; 0xC0] end,
      _ReplacementInvalidUtf8,
      "bad 4b cont b3 high")
    _assert_kind(
      h,
      recover val [0xF4; 0x90; 0x80; 0x80] end,
      _ReplacementInvalidUtf8,
      "U+110000")
    _assert_kind(
      h,
      recover val [0xF5; 0x80; 0x80; 0x80] end,
      _ReplacementInvalidUtf8,
      "F5 lead")
    _assert_kind(
      h, recover val [0xF0] end, _ReplacementInvalidUtf8, "trunc 4b 1")
    _assert_kind(
      h, recover val [0xF0; 0x90] end, _ReplacementInvalidUtf8, "trunc 4b 2")
    _assert_kind(
      h,
      recover val [0xF0; 0x90; 0x80] end,
      _ReplacementInvalidUtf8,
      "trunc 4b 3")
    _assert_kind(
      h,
      recover val [0xC3; 0xA9; 0xFF] end,
      _ReplacementInvalidUtf8,
      "2b then bad")
    _assert_kind(
      h,
      recover val [0xE2; 0x82; 0xAC; 0xFF] end,
      _ReplacementInvalidUtf8,
      "3b then bad")
    _assert_kind(
      h,
      recover val [0xF0; 0x9F; 0x98; 0x80; 0xFF] end,
      _ReplacementInvalidUtf8,
      "4b then bad")

    _assert_kind(h, "$".array(), _ReplacementTemplate, "bare $")
    _assert_kind(h, "a$0b".array(), _ReplacementTemplate, "valid + $")
    _assert_kind(h, "é$0".array(), _ReplacementTemplate, "2b + $")
    _assert_kind(h, "€$0".array(), _ReplacementTemplate, "3b + $")
    _assert_kind(h, "😀$0".array(), _ReplacementTemplate, "4b + $")
    _assert_kind(
      h,
      recover val ['$'; '0'; 0xFF] end,
      _ReplacementTemplate,
      "$ before invalid UTF-8")
    _assert_kind(
      h,
      recover val [0xFF; '$'; '0'] end,
      _ReplacementInvalidUtf8,
      "invalid UTF-8 before $")
    _assert_kind(
      h,
      recover val [0xC2; '$'; '0'] end,
      _ReplacementInvalidUtf8,
      "incomplete 2b before $")
    _assert_kind(
      h,
      recover val [0xE2; '$'; '0'] end,
      _ReplacementInvalidUtf8,
      "incomplete 3b b1 before $")
    _assert_kind(
      h,
      recover val [0xE2; 0x82; '$'] end,
      _ReplacementInvalidUtf8,
      "incomplete 3b b2 before $")
    _assert_kind(
      h,
      recover val [0xF0; '$'; '0'; '0'] end,
      _ReplacementInvalidUtf8,
      "incomplete 4b b1 before $")
    _assert_kind(
      h,
      recover val [0xF0; 0x90; '$'; '0'] end,
      _ReplacementInvalidUtf8,
      "incomplete 4b b2 before $")
    _assert_kind(
      h,
      recover val [0xF0; 0x90; 0x80; '$'] end,
      _ReplacementInvalidUtf8,
      "incomplete 4b b3 before $")

    let trim_before_dollar: String = "ab$0".trim(0, 2)
    let trim_before_bad: String =
      String.from_array(recover val [as U8: 'a'; 0xFF] end).trim(0, 1)
    let trim_mid_dollar: String = "x$0y".trim(1, 3)
    h.assert_false(trim_before_dollar.is_null_terminated(), "trim lit non-nul")
    h.assert_false(trim_before_bad.is_null_terminated(), "trim bad non-nul")
    h.assert_false(trim_mid_dollar.is_null_terminated(), "trim tpl non-nul")
    h.assert_true(
      _ScanReplacement(trim_before_dollar) is _ReplacementLiteral,
      "trimmed String before $")
    h.assert_true(
      _ScanReplacement(trim_before_bad) is _ReplacementLiteral,
      "trimmed String before 0xFF")
    h.assert_true(
      _ScanReplacement(trim_mid_dollar) is _ReplacementTemplate,
      "trimmed String with $")
    h.assert_true(
      _ScanReplacement("ab$0".array().trim(0, 2)) is _ReplacementLiteral,
      "trimmed Array before $")
    h.assert_true(
      _ScanReplacement(
        (recover val [as U8: 'a'; 0xFF] end).trim(0, 1)) is
        _ReplacementLiteral,
      "trimmed Array before 0xFF")
    h.assert_true(
      _ScanReplacement("x$0y".array().trim(1, 3)) is _ReplacementTemplate,
      "trimmed Array with $")

class \nodoc\ iso _TestReplaceFastPaths is UnitTest
  """
  `_AppendBytes.pair`, `_triple`, and `from_triple` concatenate slices and
  reject size overflows. Literal and template `Regex.replace` handle NUL bytes,
  offsets, buffer growth and shrinking, `\K`, empty matches, anchors, and
  invalid replacements across `String iso` and `Array[U8] iso` in JIT and
  interpreter modes.
  """
  fun name(): String => "regex/Regex.replace/fast-paths"

  fun _assert_triple_str(
    h: TestHelper,
    init: String,
    p1: String,
    p2: String,
    p3: String,
    msg: String)
  =>
    let s1_ptr = if p1.size() == 0 then Pointer[U8] else p1.cpointer() end
    let s2_ptr = if p2.size() == 0 then Pointer[U8] else p2.cpointer() end
    let s3_ptr = if p3.size() == 0 then Pointer[U8] else p3.cpointer() end
    match \exhaustive\ _AppendBytes._triple[String iso](
      recover String .> append(init) end,
      s1_ptr,
      p1.size(),
      s2_ptr,
      p2.size(),
      s3_ptr,
      p3.size())
    | let out: String iso =>
      h.assert_eq[String](init + p1 + p2 + p3, consume out, msg + " (String)")
    | RegexEngineError =>
      h.fail(msg + " (String) returned RegexEngineError")
    end

  fun _assert_triple_arr(
    h: TestHelper,
    init: String,
    p1: String,
    p2: String,
    p3: String,
    msg: String)
  =>
    let s1_ptr = if p1.size() == 0 then Pointer[U8] else p1.cpointer() end
    let s2_ptr = if p2.size() == 0 then Pointer[U8] else p2.cpointer() end
    let s3_ptr = if p3.size() == 0 then Pointer[U8] else p3.cpointer() end
    match \exhaustive\ _AppendBytes._triple[Array[U8] iso](
      recover Array[U8] .> append(init) end,
      s1_ptr,
      p1.size(),
      s2_ptr,
      p2.size(),
      s3_ptr,
      p3.size())
    | let out: Array[U8] iso =>
      h.assert_array_eq[U8](
        (init + p1 + p2 + p3).array(), consume out, msg + " (Array)")
    | RegexEngineError =>
      h.fail(msg + " (Array) returned RegexEngineError")
    end

  fun apply(h: TestHelper) ? =>
    let combos: Array[(String, String, String, String)] val =
      [ ("", "", "", "")
        ("", "a", "", "")
        ("", "", "b", "")
        ("", "", "", "c")
        ("", "a", "b", "")
        ("", "a", "", "c")
        ("", "", "b", "c")
        ("pre:", "aa", "bb", "cc")
        ("pre:", "x" * 40, "y" * 40, "z" * 40) ]
    for (init, p1, p2, p3) in combos.values() do
      let tag': String = "triple " + init + "/" + p1.size().string() + "/" +
        p2.size().string() + "/" + p3.size().string()
      _assert_triple_str(h, init, p1, p2, p3, tag')
      _assert_triple_arr(h, init, p1, p2, p3, tag')
    end

    h.assert_true(
      _AppendBytes._triple[String iso](
        recover String end,
        "".cpointer(),
        USize.max_value(),
        "".cpointer(),
        1,
        "".cpointer(),
        0) is RegexEngineError,
      "triple String len1+len2 overflow")
    h.assert_true(
      _AppendBytes._triple[String iso](
        recover String end,
        "".cpointer(),
        USize.max_value(),
        "".cpointer(),
        0,
        "".cpointer(),
        1) is RegexEngineError,
      "triple String add12+len3 overflow")
    h.assert_true(
      _AppendBytes._triple[String iso](
        recover String .> append("ab") end,
        "".cpointer(),
        USize.max_value() - 3,
        "".cpointer(),
        0,
        "".cpointer(),
        0) is RegexEngineError,
      "triple String near max")
    h.assert_true(
      _AppendBytes._triple[String iso](
        recover String .> append("ab") end,
        "".cpointer(),
        USize.max_value() - 1,
        "".cpointer(),
        0,
        "".cpointer(),
        0) is RegexEngineError,
      "triple String cur+add overflow")
    h.assert_true(
      _AppendBytes._triple[Array[U8] iso](
        recover Array[U8] end,
        "".cpointer(),
        USize.max_value(),
        "".cpointer(),
        1,
        "".cpointer(),
        0) is RegexEngineError,
      "triple Array len1+len2 overflow")
    h.assert_true(
      _AppendBytes._triple[Array[U8] iso](
        recover Array[U8] end,
        "".cpointer(),
        USize.max_value(),
        "".cpointer(),
        0,
        "".cpointer(),
        1) is RegexEngineError,
      "triple Array add12+len3 overflow")
    h.assert_true(
      _AppendBytes._triple[Array[U8] iso](
        recover Array[U8] .> append("ab") end,
        "".cpointer(),
        USize.max_value() - 1,
        "".cpointer(),
        0,
        "".cpointer(),
        0) is RegexEngineError,
      "triple Array cur+add overflow")
    h.assert_true(
      _AppendBytes.pair[Array[U8] iso](
        recover Array[U8] .> append("ab") end,
        "x".cpointer(),
        1,
        "".cpointer(),
        USize.max_value()) is RegexEngineError,
      "pair Array len1+len2 overflow")
    h.assert_true(
      _AppendBytes.from_triple[String iso](
        "".cpointer(),
        USize.max_value(),
        "".cpointer(),
        1,
        "".cpointer(),
        0) is RegexEngineError,
      "from_triple String ov1")
    h.assert_true(
      _AppendBytes.from_triple[String iso](
        "".cpointer(),
        USize.max_value(),
        "".cpointer(),
        0,
        "".cpointer(),
        1) is RegexEngineError,
      "from_triple String ov2")
    h.assert_true(
      _AppendBytes.from_triple[String iso](
        "".cpointer(),
        USize.max_value() - 1,
        "".cpointer(),
        0,
        "".cpointer(),
        0) is RegexEngineError,
      "from_triple String above max space")
    h.assert_true(
      _AppendBytes.from_triple[Array[U8] iso](
        "".cpointer(),
        USize.max_value(),
        "".cpointer(),
        1,
        "".cpointer(),
        0) is RegexEngineError,
      "from_triple Array ov1")
    h.assert_true(
      _AppendBytes.from_triple[Array[U8] iso](
        "".cpointer(),
        USize.max_value(),
        "".cpointer(),
        0,
        "".cpointer(),
        1) is RegexEngineError,
      "from_triple Array ov2")

    let bad_utf8: String = String.from_array(recover val [as U8: 0xFF] end)
    let bad_prefix: String =
      String.from_array(recover val [as U8: 0xFF; 'a'; 'z'; 'a'] end)
    let nul_subj: String =
      String.from_array(
        recover val [as U8: 'x'; 0x00; 'a'; 0x00; 'a'; 0x00; 'y'] end)
    let nul_lit: String =
      String.from_array(recover val [as U8: 'p'; 0x00; 'q'] end)
    let nul_lit_exp_s: String =
      String.from_array(
        recover val
          [as U8: 'x'; 0x00; 'p'; 0x00; 'q'; 0x00; 'a'; 0x00; 'y']
        end)
    let nul_lit_exp_g: String =
      String.from_array(
        recover val
          [as U8: 'x'; 0x00; 'p'; 0x00; 'q'; 0x00; 'p'; 0x00; 'q'; 0x00; 'y']
        end)
    let nul_tpl: String =
      String.from_array(recover val [as U8: '['; 0x00; '$'; '0'; 0x00; ']'] end)
    let nul_tpl_exp_s: String =
      String.from_array(
        recover val
          [ as U8: 'x'; 0x00; '['; 0x00; 'a'; 0x00; ']'; 0x00; 'a'; 0x00; 'y' ]
        end)
    let nul_tpl_exp_g: String =
      String.from_array(
        recover val
          [ as U8: 'x'; 0x00; '['; 0x00; 'a'; 0x00; ']'; 0x00; '['; 0x00; 'a'
            0x00; ']'; 0x00; 'y' ]
        end)
    let hundred_a: String = "a" * 100
    let two_hundred_a: String = "a" * 200
    let aba_bytes: Array[U8] val = "aba".array()
    let tpl_bytes: Array[U8] val = "$0/$1/$$/${g}".array()
    let empty_arr: Array[U8] val = recover val Array[U8] end
    let shrink_subj: String = ("x" * 2048) + "key=foo " + ("y" * 2048)

    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      let r_a = Regex("(?<g>a)", jit)?
      _CheckJit(h, r_a, jit)
      for global in [false; true].values() do
        let g_tag: String = " g=" + global.string() + tag'

        let lit_val: String = "\\&{}%😀"
        let exp_lit: String =
          if global then lit_val + "b" + lit_val else lit_val + "ba" end
        let ls =
          _ExpectReplace(
            h,
            r_a.replace("aba", lit_val where global = global),
            "lit s" + g_tag)?
        h.assert_eq[String](exp_lit, consume ls, "lit s" + g_tag)
        let la =
          _ExpectReplaceBytes(
            h,
            r_a.replace[Array[U8] iso]("aba", lit_val where global = global),
            "lit a" + g_tag)?
        h.assert_array_eq[U8](exp_lit.array(), consume la, "lit a" + g_tag)
        let lab =
          _ExpectReplace(
            h,
            r_a.replace(aba_bytes, lit_val.array() where global = global),
            "lit arr-in s" + g_tag)?
        h.assert_eq[String](exp_lit, consume lab, "lit arr-in s" + g_tag)
        let laa =
          _ExpectReplaceBytes(
            h,
            r_a.replace[Array[U8] iso](
              aba_bytes, lit_val.array() where global = global),
            "lit arr-in a" + g_tag)?
        h.assert_array_eq[U8](
          exp_lit.array(), consume laa, "lit arr-in a" + g_tag)

        let es =
          _ExpectReplace(
            h, r_a.replace("a", "" where global = global), "empty s" + g_tag)?
        h.assert_eq[String]("", consume es, "empty s" + g_tag)
        let ea =
          _ExpectReplaceBytes(
            h,
            r_a.replace[Array[U8] iso]("a", "" where global = global),
            "empty a" + g_tag)?
        h.assert_array_eq[U8](empty_arr, consume ea, "empty a" + g_tag)

        let exp_tpl = if global then "a/a/$/ab" + "a/a/$/a" else "a/a/$/aba" end
        let ts =
          _ExpectReplace(
            h,
            r_a.replace("aba", "$0/$1/$$/${g}" where global = global),
            "tpl s" + g_tag)?
        h.assert_eq[String](exp_tpl, consume ts, "tpl s" + g_tag)
        let ta =
          _ExpectReplaceBytes(
            h,
            r_a.replace[Array[U8] iso](
              "aba", "$0/$1/$$/${g}" where global = global),
            "tpl a" + g_tag)?
        h.assert_array_eq[U8](exp_tpl.array(), consume ta, "tpl a" + g_tag)
        let t_in_s =
          _ExpectReplace(
            h,
            r_a.replace(aba_bytes, tpl_bytes where global = global),
            "tpl arr-in s" + g_tag)?
        h.assert_eq[String](exp_tpl, consume t_in_s, "tpl arr-in s" + g_tag)
        let t_in_a =
          _ExpectReplaceBytes(
            h,
            r_a.replace[Array[U8] iso](
              aba_bytes, tpl_bytes where global = global),
            "tpl arr-in a" + g_tag)?
        h.assert_array_eq[U8](
          exp_tpl.array(), consume t_in_a, "tpl arr-in a" + g_tag)

        h.assert_true(
          r_a.replace("a", bad_utf8 where global = global) is
            RegexInvalidReplacement,
          "bad lit s" + g_tag)
        h.assert_true(
          r_a.replace[Array[U8] iso]("a", bad_utf8 where global = global) is
            RegexInvalidReplacement,
          "bad lit a" + g_tag)
        h.assert_true(
          r_a.replace("a", "$0" + bad_utf8 where global = global) is
            RegexInvalidReplacement,
          "bad tpl after $ s" + g_tag)
        h.assert_true(
          r_a.replace[Array[U8] iso](
            "a", "$0" + bad_utf8 where global = global) is
            RegexInvalidReplacement,
          "bad tpl after $ a" + g_tag)
        h.assert_true(
          r_a.replace("a", bad_utf8 + "$0" where global = global) is
            RegexInvalidReplacement,
          "bad tpl before $ s" + g_tag)
        h.assert_true(
          r_a.replace[Array[U8] iso](
            "a", bad_utf8 + "$0" where global = global) is
            RegexInvalidReplacement,
          "bad tpl before $ a" + g_tag)
        h.assert_true(
          r_a.replace("a", "${bad" where global = global) is
            RegexInvalidReplacement,
          "bad tpl syntax s" + g_tag)
        h.assert_true(
          r_a.replace[Array[U8] iso]("a", "${bad" where global = global) is
            RegexInvalidReplacement,
          "bad tpl syntax a" + g_tag)
        h.assert_true(
          r_a.replace("a", "$99" where global = global) is
            RegexInvalidReplacement,
          "bad tpl group s" + g_tag)
        h.assert_true(
          r_a.replace[Array[U8] iso]("a", "$99" where global = global) is
            RegexInvalidReplacement,
          "bad tpl group a" + g_tag)
        h.assert_true(
          r_a.replace("bbb", bad_utf8 where global = global) is RegexNoMatch,
          "nomatch bad lit" + g_tag)
        h.assert_true(
          r_a.replace("bbb", "${bad" where global = global) is RegexNoMatch,
          "nomatch bad tpl" + g_tag)

        let bp_lit_exp: String =
          if global then
            String.from_array(recover val [as U8: 0xFF; 'X'; 'z'; 'X'] end)
          else
            String.from_array(recover val [as U8: 0xFF; 'X'; 'z'; 'a'] end)
          end
        let bpls =
          _ExpectReplace(
            h,
            r_a.replace(bad_prefix, "X", 1 where global = global),
            "bad_prefix lit s" + g_tag)?
        h.assert_eq[String](
          bp_lit_exp, consume bpls, "bad_prefix lit s" + g_tag)
        let bpla =
          _ExpectReplaceBytes(
            h,
            r_a.replace[Array[U8] iso](
              bad_prefix, "X", 1 where global = global),
            "bad_prefix lit a" + g_tag)?
        h.assert_array_eq[U8](
          bp_lit_exp.array(), consume bpla, "bad_prefix lit a" + g_tag)

        let bp_tpl_exp: String =
          if global then
            String.from_array(
              recover val [as U8: 0xFF; '['; 'a'; ']'; 'z'; '['; 'a'; ']'] end)
          else
            String.from_array(
              recover val [as U8: 0xFF; '['; 'a'; ']'; 'z'; 'a'] end)
          end
        let bpts =
          _ExpectReplace(
            h,
            r_a.replace(bad_prefix, "[$0]", 1 where global = global),
            "bad_prefix tpl s" + g_tag)?
        h.assert_eq[String](
          bp_tpl_exp, consume bpts, "bad_prefix tpl s" + g_tag)
        let bpta =
          _ExpectReplaceBytes(
            h,
            r_a.replace[Array[U8] iso](
              bad_prefix, "[$0]", 1 where global = global),
            "bad_prefix tpl a" + g_tag)?
        h.assert_array_eq[U8](
          bp_tpl_exp.array(), consume bpta, "bad_prefix tpl a" + g_tag)

        let nul_lit_exp = if global then nul_lit_exp_g else nul_lit_exp_s end
        let nls =
          _ExpectReplace(
            h,
            r_a.replace(nul_subj, nul_lit where global = global),
            "nul lit s" + g_tag)?
        h.assert_eq[String](nul_lit_exp, consume nls, "nul lit s" + g_tag)
        let nla =
          _ExpectReplaceBytes(
            h,
            r_a.replace[Array[U8] iso](nul_subj, nul_lit where global = global),
            "nul lit a" + g_tag)?
        h.assert_array_eq[U8](
          nul_lit_exp.array(), consume nla, "nul lit a" + g_tag)

        let nul_tpl_exp = if global then nul_tpl_exp_g else nul_tpl_exp_s end
        let ns =
          _ExpectReplace(
            h,
            r_a.replace(nul_subj, nul_tpl where global = global),
            "nul tpl s" + g_tag)?
        h.assert_eq[String](nul_tpl_exp, consume ns, "nul tpl s" + g_tag)
        let na =
          _ExpectReplaceBytes(
            h,
            r_a.replace[Array[U8] iso](nul_subj, nul_tpl where global = global),
            "nul tpl a" + g_tag)?
        h.assert_array_eq[U8](
          nul_tpl_exp.array(), consume na, "nul tpl a" + g_tag)
      end
      r_a.dispose()

      let r_plus = Regex("a+", jit)?
      _CheckJit(h, r_plus, jit)
      let ov_s: String val =
        _ExpectReplace(
          h, r_plus.replace(hundred_a, "$0$0"), "ov single s" + tag')?
      h.assert_eq[String](two_hundred_a, ov_s, "ov single s" + tag')
      h.assert_eq[USize](200, ov_s.space(), "ov single s exact space" + tag')
      let ov_a: Array[U8] val =
        _ExpectReplaceBytes(
          h,
          r_plus.replace[Array[U8] iso](hundred_a, "$0$0"),
          "ov single a" + tag')?
      h.assert_array_eq[U8](two_hundred_a.array(), ov_a, "ov single a" + tag')

      for n in [as USize: 62; 63; 64; 127; 128].values() do
        let sub: String = "a" * n
        let bt: String = "b=" + n.string() + tag'
        let bs = _ExpectReplace(h, r_plus.replace(sub, "$0"), bt + " s")?
        h.assert_eq[String](sub, consume bs, bt + " s")
        let ba =
          _ExpectReplaceBytes(
            h, r_plus.replace[Array[U8] iso](sub, "$0"), bt + " a")?
        h.assert_array_eq[U8](sub.array(), consume ba, bt + " a")
      end

      let trim_lit_v: String = "XY$0".trim(0, 2)
      let trim_bad_v: String =
        String.from_array(recover val [as U8: 'Z'; 0xFF] end).trim(0, 1)
      let trim_tpl_v: String = "x$0y".trim(1, 3)
      h.assert_false(trim_lit_v.is_null_terminated(), "rep trim lit non-nul")
      h.assert_false(trim_bad_v.is_null_terminated(), "rep trim bad non-nul")
      h.assert_false(trim_tpl_v.is_null_terminated(), "rep trim tpl non-nul")
      let t_lit_r =
        _ExpectReplace(h, r_plus.replace("aa", trim_lit_v), "trim lit" + tag')?
      h.assert_eq[String]("XY", consume t_lit_r, "trim lit" + tag')
      let t_lit_a =
        _ExpectReplaceBytes(
          h,
          r_plus.replace[Array[U8] iso]("aa", trim_lit_v),
          "trim lit a" + tag')?
      h.assert_array_eq[U8]("XY".array(), consume t_lit_a, "trim lit a" + tag')
      let t_bad_r =
        _ExpectReplace(h, r_plus.replace("aa", trim_bad_v), "trim bad" + tag')?
      h.assert_eq[String]("Z", consume t_bad_r, "trim bad" + tag')
      let t_bad_a =
        _ExpectReplaceBytes(
          h,
          r_plus.replace[Array[U8] iso]("aa", trim_bad_v),
          "trim bad a" + tag')?
      h.assert_array_eq[U8]("Z".array(), consume t_bad_a, "trim bad a" + tag')
      let t_tpl_r =
        _ExpectReplace(h, r_plus.replace("aa", trim_tpl_v), "trim tpl" + tag')?
      h.assert_eq[String]("aa", consume t_tpl_r, "trim tpl" + tag')
      let t_tpl_a =
        _ExpectReplaceBytes(
          h,
          r_plus.replace[Array[U8] iso]("aa", trim_tpl_v),
          "trim tpl a" + tag')?
      h.assert_array_eq[U8]("aa".array(), consume t_tpl_a, "trim tpl a" + tag')
      r_plus.dispose()

      let r_shrink = Regex("(?s).*key=(\\w+).*", jit)?
      _CheckJit(h, r_shrink, jit)
      let sh_s: String val =
        _ExpectReplace(
          h, r_shrink.replace(shrink_subj, "$1"), "shrink s" + tag')?
      h.assert_eq[String]("foo", sh_s, "shrink s" + tag')
      h.assert_true(sh_s.space() <= 64, "shrink s bounded space" + tag')
      let sh_a: Array[U8] val =
        _ExpectReplaceBytes(
          h,
          r_shrink.replace[Array[U8] iso](shrink_subj, "$1"),
          "shrink a" + tag')?
      h.assert_array_eq[U8]("foo".array(), sh_a, "shrink a" + tag')
      h.assert_true(sh_a.space() <= 64, "shrink a bounded space" + tag')
      r_shrink.dispose()

      let r_emp = Regex("a()", jit)?
      _CheckJit(h, r_emp, jit)
      let emps =
        _ExpectReplace(h, r_emp.replace("a", "$1"), "emp tpl s" + tag')?
      h.assert_eq[String]("", consume emps, "emp tpl s" + tag')
      let empa =
        _ExpectReplaceBytes(
          h, r_emp.replace[Array[U8] iso]("a", "$1"), "emp tpl a" + tag')?
      h.assert_array_eq[U8](empty_arr, consume empa, "emp tpl a" + tag')
      r_emp.dispose()

      let r_k = Regex("a\\Kb", jit)?
      _CheckJit(h, r_k, jit)
      let kls =
        _ExpectReplace(h, r_k.replace("xabz", "Y", 1), "k lit s" + tag')?
      h.assert_eq[String]("xaYz", consume kls, "k lit s" + tag')
      let kla =
        _ExpectReplaceBytes(
          h, r_k.replace[Array[U8] iso]("xabz", "Y", 1), "k lit a" + tag')?
      h.assert_array_eq[U8]("xaYz".array(), consume kla, "k lit a" + tag')
      let kts =
        _ExpectReplace(h, r_k.replace("xabz", "[$0]", 1), "k tpl s" + tag')?
      h.assert_eq[String]("xa[b]z", consume kts, "k tpl s" + tag')
      let kta =
        _ExpectReplaceBytes(
          h, r_k.replace[Array[U8] iso]("xabz", "[$0]", 1), "k tpl a" + tag')?
      h.assert_array_eq[U8]("xa[b]z".array(), consume kta, "k tpl a" + tag')
      r_k.dispose()

      let r_star = Regex("a*", jit)?
      let r_zero = Regex("", jit)?
      _CheckJit(h, r_star, jit)
      _CheckJit(h, r_zero, jit)
      for global in [false; true].values() do
        let g_tag: String = " g=" + global.string() + tag'

        let zs_str =
          _ExpectReplace(
            h,
            r_zero.replace("", "[$0]" where global = global),
            "z str" + g_tag)?
        h.assert_eq[String]("[]", consume zs_str, "z str" + g_tag)
        let zs_arr =
          _ExpectReplaceBytes(
            h,
            r_zero.replace[Array[U8] iso](
              empty_arr, "[$0]" where global = global),
            "z arr" + g_tag)?
        h.assert_array_eq[U8]("[]".array(), consume zs_arr, "z arr" + g_tag)

        let exp_s0 = if global then "[]b[]b[]" else "[]bb" end
        let s0_s =
          _ExpectReplace(
            h,
            r_star.replace("bb", "[$0]", 0 where global = global),
            "star 0 s" + g_tag)?
        h.assert_eq[String](exp_s0, consume s0_s, "star 0 s" + g_tag)
        let s0_a =
          _ExpectReplaceBytes(
            h,
            r_star.replace[Array[U8] iso](
              "bb", "[$0]", 0 where global = global),
            "star 0 a" + g_tag)?
        h.assert_array_eq[U8](exp_s0.array(), consume s0_a, "star 0 a" + g_tag)

        let exp_s1 = if global then "b[]b[]" else "b[]b" end
        let s1_s =
          _ExpectReplace(
            h,
            r_star.replace("bb", "[$0]", 1 where global = global),
            "star 1 s" + g_tag)?
        h.assert_eq[String](exp_s1, consume s1_s, "star 1 s" + g_tag)
        let s1_a =
          _ExpectReplaceBytes(
            h,
            r_star.replace[Array[U8] iso](
              "bb", "[$0]", 1 where global = global),
            "star 1 a" + g_tag)?
        h.assert_array_eq[U8](exp_s1.array(), consume s1_a, "star 1 a" + g_tag)

        let s2_s =
          _ExpectReplace(
            h,
            r_star.replace("bb", "[$0]", 2 where global = global),
            "star 2 s" + g_tag)?
        h.assert_eq[String]("bb[]", consume s2_s, "star 2 s" + g_tag)
        let s2_a =
          _ExpectReplaceBytes(
            h,
            r_star.replace[Array[U8] iso](
              "bb", "[$0]", 2 where global = global),
            "star 2 a" + g_tag)?
        h.assert_array_eq[U8]("bb[]".array(), consume s2_a, "star 2 a" + g_tag)
      end
      r_star.dispose()
      r_zero.dispose()

      let r_anc = Regex("a", jit where options = [RegexAnchored])?
      let r_end = Regex("a", jit where options = [RegexEndAnchored])?
      _CheckJit(h, r_anc, jit)
      _CheckJit(h, r_end, jit)
      for global in [false; true].values() do
        let g_tag: String = " g=" + global.string() + tag'

        let exp_anc0 = if global then "[a][a]ba" else "[a]aba" end
        let anc0_s =
          _ExpectReplace(
            h,
            r_anc.replace("aaba", "[$0]", 0 where global = global),
            "anc 0 s" + g_tag)?
        h.assert_eq[String](exp_anc0, consume anc0_s, "anc 0 s" + g_tag)
        let anc0_a =
          _ExpectReplaceBytes(
            h,
            r_anc.replace[Array[U8] iso](
              "aaba", "[$0]", 0 where global = global),
            "anc 0 a" + g_tag)?
        h.assert_array_eq[U8](
          exp_anc0.array(), consume anc0_a, "anc 0 a" + g_tag)

        let anc1_s =
          _ExpectReplace(
            h,
            r_anc.replace("ba", "[$0]", 1 where global = global),
            "anc 1 s" + g_tag)?
        h.assert_eq[String]("b[a]", consume anc1_s, "anc 1 s" + g_tag)
        let anc1_a =
          _ExpectReplaceBytes(
            h,
            r_anc.replace[Array[U8] iso](
              "ba", "[$0]", 1 where global = global),
            "anc 1 a" + g_tag)?
        h.assert_array_eq[U8]("b[a]".array(), consume anc1_a, "anc 1 a" + g_tag)

        let end0_s =
          _ExpectReplace(
            h,
            r_end.replace("baa", "[$0]", 0 where global = global),
            "end 0 s" + g_tag)?
        h.assert_eq[String]("ba[a]", consume end0_s, "end 0 s" + g_tag)
        let end0_a =
          _ExpectReplaceBytes(
            h,
            r_end.replace[Array[U8] iso](
              "baa", "[$0]", 0 where global = global),
            "end 0 a" + g_tag)?
        h.assert_array_eq[U8](
          "ba[a]".array(), consume end0_a, "end 0 a" + g_tag)

        let end1_s =
          _ExpectReplace(
            h,
            r_end.replace("baa", "[$0]", 1 where global = global),
            "end 1 s" + g_tag)?
        h.assert_eq[String]("ba[a]", consume end1_s, "end 1 s" + g_tag)
        let end1_a =
          _ExpectReplaceBytes(
            h,
            r_end.replace[Array[U8] iso](
              "baa", "[$0]", 1 where global = global),
            "end 1 a" + g_tag)?
        h.assert_array_eq[U8](
          "ba[a]".array(), consume end1_a, "end 1 a" + g_tag)
      end
      r_anc.dispose()
      r_end.dispose()
    end

    // Allocation counts do not detect retries on PCRE2 builds where
    // pcre2_substitute_8 does not allocate.
    let exp_code = _Compile("a+", 0)
    if exp_code.is_null() then
      h.fail("expand_replacement compile failed")
      error
    end
    let exp_m = @pcre2_match_data_create_from_pattern_8(exp_code, Pointer[U8])
    if exp_m.is_null() then
      @pcre2_code_free_8(exp_code)
      h.fail("expand_replacement match data alloc failed")
      error
    end
    let tpl_self: String = "$0"
    let direct_cases: Array[(USize, USize)] val =
      [ (USize(63), USize(63))
        (USize(64), USize(127))
        (USize(127), USize(127)) ]
    for (n, expected_space) in direct_cases.values() do
      let sub: String = "a" * n
      (let mrc, let mopts) =
        _PCRE2Match.match_into(
          exp_code, exp_m, sub.cpointer(), sub.size(), 0, 0)
      h.assert_true(mrc > 0, "direct expand match " + n.string())
      let rep_buf = String(63)
      let rc =
        _PCRE2Match.expand_replacement(
          exp_code,
          exp_m,
          sub.cpointer(),
          sub.size(),
          0,
          mopts,
          tpl_self.cpointer(),
          tpl_self.size(),
          rep_buf)
      h.assert_true(rc > 0, "direct expand rc " + n.string())
      h.assert_eq[String](sub, rep_buf.clone(), "direct expand " + n.string())
      h.assert_eq[USize](
        expected_space, rep_buf.space(), "direct expand space " + n.string())
    end
    let err_sub: String = "a"
    (let emrc, let emopts) =
      _PCRE2Match.match_into(
        exp_code, exp_m, err_sub.cpointer(), err_sub.size(), 0, 0)
    h.assert_true(emrc > 0, "direct expand err match")
    let bad_tpl: String = "xyz${bad"
    let err_buf = String(63)
    let err_rc =
      _PCRE2Match.expand_replacement(
        exp_code,
        exp_m,
        err_sub.cpointer(),
        err_sub.size(),
        0,
        emopts,
        bad_tpl.cpointer(),
        bad_tpl.size(),
        err_buf)
    h.assert_true(err_rc <= 0, "direct expand err rc")
    h.assert_eq[USize](0, err_buf.size(), "direct expand err size")
    h.assert_true(err_buf.is_null_terminated(), "direct expand err nul")
    @pcre2_match_data_free_8(exp_m)
    @pcre2_code_free_8(exp_code)

class \nodoc\ iso _TestReplacePathEquivalenceProp
  is Property[(Array[U8] val, Array[U8] val, USize)]
  """
  Literal and PCRE2 template replacements return the same outcomes and bytes
  across single and global `Regex.replace`, `String iso` and `Array[U8] iso`
  outputs, and JIT and interpreter modes.
  """
  fun name(): String => "regex/Regex.replace/path-equivalence"

  fun gen(): Generator[(Array[U8] val, Array[U8] val, USize)] =>
    let subj_chunk_gen =
      Generators.frequency[String](
        [ (3, Generators.one_of[String](["a"; "b"; ","; "\0"]))
          (2, _UnicodeScalarGen()) ])
    let subj_gen =
      Generators.array_of[String](subj_chunk_gen where from = 0, to = 8)
        .map[Array[U8] val]({(parts: Array[String]): Array[U8] val =>
          let out = recover String end
          for p in parts.values() do
            out.append(p)
          end
          let s: String = consume out
          // The trim makes the subject's allocation end at its last byte.
          (s + "!").array().trim(0, s.size())
        })
    let non_dollar_ascii_gen =
      Generators.frequency[U8](
        [ (1, Generators.u8(0, 0x23))
          (3, Generators.u8(0x25, 0x7F)) ])
        .map[String]({(b: U8): String =>
          String.from_array(recover val [b] end)
        })
    let lit_chunk_gen =
      Generators.frequency[String](
        [ (3, non_dollar_ascii_gen)
          (2, _UnicodeScalarGen()) ])
    let short_lit_gen =
      Generators.array_of[String](lit_chunk_gen where from = 0, to = 6)
        .map[Array[U8] val]({(parts: Array[String]): Array[U8] val =>
          let out = recover String end
          for p in parts.values() do
            out.append(p)
          end
          let s: String = consume out
          s.array()
        })
    let long_lit_gen =
      Generators.usize(64, 100)
        .map[Array[U8] val]({(n: USize): Array[U8] val => ("x" * n).array() })
    let lit_gen =
      Generators.frequency[Array[U8] val](
        [ (4, short_lit_gen)
          (1, long_lit_gen) ])
    Generators.zip2[Array[U8] val, Array[U8] val](subj_gen, lit_gen)
      .flat_map[(Array[U8] val, Array[U8] val, USize)](
        {(pair: (Array[U8] val, Array[U8] val))
          : Generator[(Array[U8] val, Array[U8] val, USize)]
        =>
          (let subj, let lit) = pair
          let n = subj.size()
          let boundaries: Array[USize] val =
            recover val
              let bs = Array[USize]
              var i: USize = 0
              while i < n do
                try
                  if (subj(i)? and 0xC0) != 0x80 then
                    bs.push(i)
                  end
                else
                  _Unreachable()
                end
                i = i + 1
              end
              bs .> push(n)
            end
          let off_gen =
            Generators.frequency[USize](
              [ (4, Generators.unit[USize](0))
                (5, Generators.one_of[USize](boundaries))
                (1, Generators.usize(0, n)) ])
          off_gen.map[(Array[U8] val, Array[U8] val, USize)](
            {(off: USize): (Array[U8] val, Array[U8] val, USize) =>
              (subj, lit, off)
            })
        })

  fun _outcome_bytes(
    res: (String iso | Array[U8] iso | RegexNoMatch | RegexReplaceError))
    : (Array[U8] val | String)
  =>
    match \exhaustive\ consume res
    | let s: String iso =>
      let sv: String val = consume s
      sv.array()
    | let a: Array[U8] iso => consume a
    | RegexNoMatch => "nomatch"
    | let err: RegexReplaceError => _ErrorTag(err)
    end

  fun _assert_same(
    h: PropertyHelper,
    expected: (Array[U8] val | String),
    actual: (Array[U8] val | String),
    msg: String)
  =>
    match (expected, actual)
    | (let e: Array[U8] val, let a: Array[U8] val) =>
      h.assert_array_eq[U8](e, a, msg)
    | (let e: String, let a: String) =>
      h.assert_eq[String](e, a, msg)
    else
      h.fail("outcome kind mismatch: " + msg)
    end

  fun _oracle_replace(
    r: Regex box,
    subj: Array[U8] val,
    lit: Array[U8] val,
    off: USize,
    global: Bool)
    : (Array[U8] val | String)
  =>
    let it = r.matches(subj, off)
    if not it.has_next() then
      return "nomatch"
    end
    let out = recover Array[U8] end
    var copy_from: USize = 0
    for item in it do
      match \exhaustive\ item
      | let m: Match =>
        let start = m.start_pos()
        let finish = m.end_pos_exclusive()
        m.dispose()
        out.append(subj.trim(copy_from, start))
        out.append(lit)
        copy_from = finish
        if not global then
          break
        end
      | let err: RegexMatchError =>
        return _ErrorTag(err)
      end
    end
    out.append(subj.trim(copy_from, subj.size()))
    consume out

  fun property(
    sample: (Array[U8] val, Array[U8] val, USize),
    h: PropertyHelper)
    ?
  =>
    (let subj, let lit, let off) = sample
    let tpl: Array[U8] val =
      recover val
        Array[U8](lit.size() + 4) .> append("${1}") .> append(lit)
      end
    let patterns: Array[String] val = ["(?:a)()"; "(?:a*)()"; "(?:a|,)()"]
    for pat in patterns.values() do
      let r_jit = Regex(pat, true)?
      let r_int = Regex(pat, false)?
      _CheckJit(h, r_jit, true)
      _CheckJit(h, r_int, false)
      for global in [false; true].values() do
        let g_tag: String = pat + " g=" + global.string()
        let expected = _oracle_replace(r_int, subj, lit, off, global)
        let engines = [(r_jit, " jit=true"); (r_int, " jit=false")]
        for (r, j_name) in engines.values() do
          let tag': String = g_tag + j_name
          let lit_s =
            _outcome_bytes(r.replace(subj, lit, off where global = global))
          let lit_a =
            _outcome_bytes(
              r.replace[Array[U8] iso](subj, lit, off where global = global))
          let tpl_s =
            _outcome_bytes(r.replace(subj, tpl, off where global = global))
          let tpl_a =
            _outcome_bytes(
              r.replace[Array[U8] iso](subj, tpl, off where global = global))
          _assert_same(h, expected, lit_s, "oracle vs lit s " + tag')
          _assert_same(h, expected, lit_a, "oracle vs lit a " + tag')
          _assert_same(h, expected, tpl_s, "oracle vs tpl s " + tag')
          _assert_same(h, expected, tpl_a, "oracle vs tpl a " + tag')
        end
      end
      r_jit.dispose()
      r_int.dispose()
    end

class \nodoc\ iso _TestReplaceMatchAtEndOfFullSubject is UnitTest
  """
  Single and global `Regex.replace` return the expected bytes when a match
  ends at the last byte of a subject whose allocation ends there: an
  `Array[U8]` whose `size()` equals `space()`, and a `String` that isn't
  null-terminated and whose `size()` equals `space()`.
  """
  fun name(): String => "regex/Regex.replace/match-at-end-of-full-subject"

  fun apply(h: TestHelper) ? =>
    let full_arr = (recover val Array[U8].init('a', 65) end).trim(0, 64)
    h.assert_eq[USize](full_arr.size(), full_arr.space(), "array is full")
    let full_str = ("a" * 65).trim(0, 64)
    h.assert_eq[USize](full_str.size(), full_str.space(), "string is full")
    h.assert_false(full_str.is_null_terminated(), "string has no NUL")

    let subjects: Array[(String, ByteSeq)] val =
      [("array", full_arr); ("string", full_str)]
    let r_last = Regex("a$")?
    let r_each = Regex("a")?
    let r_run = Regex("a*")?
    for (kind, subject) in subjects.values() do
      let single =
        _ExpectReplace(h, r_last.replace(subject, "X"), kind + " single")?
      h.assert_eq[String](("a" * 63) + "X", consume single, kind + " single")

      let each =
        _ExpectReplace(
          h,
          r_each.replace(subject, "X" where global = true),
          kind + " global each")?
      h.assert_eq[String]("X" * 64, consume each, kind + " global each")

      // The empty match at the end follows a match that ends there.
      let run =
        _ExpectReplace(
          h,
          r_run.replace(subject, "X" where global = true),
          kind + " global run")?
      h.assert_eq[String]("XX", consume run, kind + " global run")
    end
    r_last.dispose()
    r_each.dispose()
    r_run.dispose()
