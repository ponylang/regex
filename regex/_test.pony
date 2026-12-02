use "pony_test"

use @pcre2_config_8[I32](what: U32, where_to: Pointer[U32] tag)
use @pcre2_general_context_create_8[Pointer[U8]](
  private_malloc: Pointer[None] tag,
  private_free: Pointer[None] tag,
  memory_data: _AllocCounter ref)
use @pcre2_general_context_free_8[None](gcontext: Pointer[U8] tag)
use @malloc[Pointer[U8]](size: USize)
use @free[None](ptr: Pointer[U8])

class \nodoc\ _AllocCounter
  var allocs: USize = 0
  var frees: USize = 0
  var fail: Bool = false
  var fail_at: (USize | None) = None

  fun ref reset() =>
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
    test(_TestEq)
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

primitive \nodoc\ _CheckAttempt
  """
  Fails the test unless the iterator's latest attempt started at or before
  the end of the subject, on a character boundary.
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
      h.fail(what + ": next attempt at bad offset " + a.string())
      error
    end

primitive \nodoc\ _Iterate
  """
  Drains `it` and returns each match as "start,end". Fails the test when
  has_next and next disagree, when the count exceeds 2 * size + 2 (at most two
  matches start at each offset), when the next attempt starts past the end of
  the subject or inside a character, or when `end_pos_exclusive()` differs
  from the start plus the size of the matched text.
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
      let m =
        try
          it.next()?
        else
          h.fail(what + ": has_next was true but next errored")
          error
        end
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
      let got = _Iterate(h, MatchIterator(r, subject, offset), subject, what)?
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
        h.assert_eq[USize](expect, it.next()?.start_pos(), j)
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
        let m = try it2.next()? else break end
        got.push(m.start_pos().string() + "," +
          (m.start_pos() + m(0)?.size()).string())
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
        let m = it.next()?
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

      let single = r("a\r\nb")?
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
      // Dispose after the iterator has prefetched its first match.
      let r1 = Regex("a", jit)?
      _CheckJit(h, r1, jit)
      let it1 = r1.matches("aaa")
      let p1 = it1._peek() as Match box
      h.assert_false(p1._disposed(), "p1 before dispose " + j)
      r1.dispose()
      h.assert_false(it1.has_next(), j)
      h.assert_false(try it1.next()?; true else false end, j)
      h.assert_true(p1._disposed(), "p1 after next " + j)
      h.assert_true(it1._peek() is None, "it1 peek after next " + j)

      // Dispose in the middle of iteration.
      let r2 = Regex("a", jit)?
      _CheckJit(h, r2, jit)
      let it2 = r2.matches("aaa")
      let first = it2.next()?
      h.assert_eq[USize](0, first.start_pos(), j)
      first.dispose()
      h.assert_true(it2.has_next(), j)
      let p2 = it2._peek() as Match box
      h.assert_false(p2._disposed(), "p2 before dispose " + j)
      r2.dispose()
      h.assert_false(it2.has_next(), j)
      h.assert_false(try it2.next()?; true else false end, j)
      h.assert_true(p2._disposed(), "p2 after next " + j)
      h.assert_true(it2._peek() is None, "it2 peek after next " + j)
      h.assert_false(try it2.next()?; true else false end, j)

      // Dispose before matches. This case passes through the null check in
      // Regex._match, not the iterator's disposal check.
      let r3 = Regex("a", jit)?
      _CheckJit(h, r3, jit)
      r3.dispose()
      let it3 = r3.matches("aaa")
      h.assert_false(it3.has_next(), j)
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
        let m = it.next()?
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
            let m = it.next()?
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
          let found =
            try
              let options =
                if last_empty then _PCRE2.not_empty_atstart() else 0 end
              @pcre2_match_data_free_8(r._match(s, prev_end, options)?)
              true
            else
              false
            end
          if found then
            h.fail(what + ": a match remains from " + prev_end.string())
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
      let m1 = r1("abbc")?
      h.assert_eq[USize](1, m1.start_pos(), j)
      h.assert_eq[USize](3, m1.end_pos_exclusive(), j)

      let r2 = Regex("x?", jit)?
      _CheckJit(h, r2, jit)
      h.assert_eq[USize](0, r2("ab")?.end_pos_exclusive(), j)
      h.assert_eq[USize](1, r2("ab", 1)?.end_pos_exclusive(), j)
      h.assert_eq[USize](2, r2("ab", 2)?.end_pos_exclusive(), j)

      let r3 = Regex("a\\Kb", jit)?
      _CheckJit(h, r3, jit)
      let m3 = r3("xab")?
      h.assert_eq[USize](2, m3.start_pos(), j)
      h.assert_eq[USize](3, m3.end_pos_exclusive(), j)

      let r4 = Regex("é", jit)?
      _CheckJit(h, r4, jit)
      let m4 = r4("aéb")?
      h.assert_eq[USize](1, m4.start_pos(), j)
      h.assert_eq[USize](3, m4.end_pos_exclusive(), j)
      h.assert_eq[USize](2, m4.end_pos(), j)

      // With `\K` inside a lookahead, PCRE2 reports a match that ends before
      // it starts. Only that order is part of the end_pos_exclusive contract,
      // so only the order is checked.
      let r5 = Regex._create_allow_lookaround_bsk("(?=ab\\K)", jit)?
      _CheckJit(h, r5, jit)
      let m5 = r5("abab")?
      h.assert_true(m5.end_pos_exclusive() < m5.start_pos(), j)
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
      let m1 = r1("xab")?
      h.assert_eq[USize](2, m1.start_pos(), j)
      h.assert_eq[String]("b", m1(0)?, j)
      h.assert_eq[USize](2, m1.end_pos(), j)

      let r2 = Regex("a\\Ka", jit)?
      _CheckJit(h, r2, jit)
      let m2 = r2("aaa")?
      h.assert_eq[USize](1, m2.start_pos(), j)
      h.assert_eq[USize](1, m2.end_pos(), j)

      // An empty match: end_pos is start_pos - 1, wrapping at offset 0.
      let r3 = Regex("x?", jit)?
      _CheckJit(h, r3, jit)
      h.assert_eq[USize](USize.max_value(), r3("ab")?.end_pos(), j)
      h.assert_eq[USize](0, r3("ab", 1)?.end_pos(), j)
    end

class \nodoc\ iso _TestSplitBoundaries is UnitTest
  fun name(): String => "regex/Regex.split/boundaries"

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let j: String = "jit=" + jit.string()
      let k = Regex("a\\Kb", jit)?
      _CheckJit(h, k, jit)
      h.assert_array_eq[String](["xa"; "y"], k.split("xaby")?, j)
      h.assert_array_eq[String](["aa"], k.split("aab")?, j)
      h.assert_array_eq[String](["a"; "a"], k.split("abab")?, j)
      let ek = Regex("a\\K", jit)?
      _CheckJit(h, ek, jit)
      h.assert_array_eq[String](["xay"], ek.split("xay")?, j)
      let la = Regex("(?=y)", jit)?
      _CheckJit(h, la, jit)
      h.assert_array_eq[String](["xay"], la.split("xay")?, j)
      let c = Regex(",", jit)?
      _CheckJit(h, c, jit)
      h.assert_array_eq[String](Array[String], c.split("a,b", 3)?, j)
      h.assert_array_eq[String](Array[String], c.split("a,b", 5)?, j)
      h.assert_array_eq[String](["a"; "b"; ""; "c"], c.split("a,b,,c")?, j)
      h.assert_array_eq[String](["a"; "b"], c.split("a,b,")?, j)
      h.assert_array_eq[String](["a"; "b"; ""], c.split("a,b,,")?, j)
      h.assert_array_eq[String]([""], c.split(",")?, j)
      h.assert_array_eq[String](Array[String], c.split("")?, j)
      h.assert_array_eq[String](["b"; "c"], c.split("a,b,c", 2)?, j)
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
        let pieces: Array[String] val = r.split(s)?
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
            let m = it.next()?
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
          h.assert_array_eq[String](expect, r.split(s)?, what)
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
    let m = r("ab1234")?
    h.assert_eq[String](m(0)?, "1234")
    h.assert_eq[USize](USize(2), m.start_pos())
    h.assert_eq[USize](USize(5), m.end_pos())

class \nodoc\ iso _TestGroups is UnitTest
  """
  Tests basic compilation and matching.
  """
  fun name(): String => "regex/Regex.groups"

  fun apply(h: TestHelper) ? =>
    let r = Regex("""(\d+)?\.(\d+)?""")?
    let m1 = r("123.456")?
    h.assert_eq[String](m1(0)?, "123.456")
    h.assert_eq[String](m1(1)?, "123")
    h.assert_eq[String](m1(2)?, "456")
    h.assert_array_eq[String](m1.groups(), ["123"; "456"])

    let m2 = r("123.")?
    h.assert_eq[String](m2(0)?, "123.")
    h.assert_eq[String](m2(1)?, "123")
    h.assert_error({() ? => m2(2)? })
    h.assert_array_eq[String](m2.groups(), ["123"; ""])

    let m3 = r(".456")?
    h.assert_eq[String](m3(0)?, ".456")
    h.assert_error({() ? => m3(1)? })
    h.assert_eq[String](m3(2)?, "456")
    h.assert_array_eq[String](m3.groups(), [""; "456"])

class \nodoc\ iso _TestEq is UnitTest
  """
  Tests eq operator.
  """
  fun name(): String => "regex/Regex.eq"

  fun apply(h: TestHelper) ? =>
    let r = Regex("\\d+")?
    h.assert_true(r == "1234", """ \d+ =~ "1234" """)
    h.assert_true(r != "asdf", """ \d+ !~ "asdf" """)

class \nodoc\ iso _TestMatchIterator is UnitTest
  """
  Tests the match iterator
  """
  fun name(): String => "regex/Regex.matches"

  fun apply(h: TestHelper) ? =>
    let r = Regex("([+-]?\\s*\\d+[dD]\\d+|[+-]?\\s*\\d+)")?
    let matches = r.matches("9d6+4d20+30-5d5+12-60")

    let m1 = matches.next()?
    h.assert_eq[String](m1(0)?, "9d6")
    let m2 = matches.next()?
    h.assert_eq[String](m2(0)?, "+4d20")
    let m3 = matches.next()?
    h.assert_eq[String](m3(0)?, "+30")
    let m4 = matches.next()?
    h.assert_eq[String](m4(0)?, "-5d5")
    let m5 = matches.next()?
    h.assert_eq[String](m5(0)?, "+12")
    let m6 = matches.next()?
    h.assert_eq[String](m6(0)?, "-60")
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
      Regex("\\d+")?.split("ab12cd34ef")?)
    h.assert_array_eq[String](["abcdef"], Regex("\\d*")?.split("abcdef")?)
    h.assert_array_eq[String](["abc"; "def"], Regex("\\d*")?.split("abc1def")?)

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
      h.assert_false(Regex("abc", jit)? == "ABC", j)
      h.assert_true(
        Regex("abc", jit where options = [RegexCaseless])? == "ABC", j)

      h.assert_false(Regex("^b", jit)? == "a\nb", j)
      h.assert_true(
        Regex("^b", jit where options = [RegexMultiline])? == "a\nb", j)

      h.assert_false(Regex("a.b", jit)? == "a\nb", j)
      h.assert_true(
        Regex("a.b", jit where options = [RegexDotAll])? == "a\nb", j)

      h.assert_eq[USize](1, Regex("b", jit)?("ab")?.start_pos(), j)
      let anchored = Regex("b", jit where options = [RegexAnchored])?
      h.assert_false(anchored == "ab", j)
      h.assert_eq[USize](1, anchored("ab", 1)?.start_pos(), j)

      h.assert_true(Regex("a", jit)? == "ab", j)
      let end_anchored = Regex("a", jit where options = [RegexEndAnchored])?
      h.assert_false(end_anchored == "ab", j)
      h.assert_eq[USize](1, end_anchored("ba")?.start_pos(), j)
    end

class \nodoc\ iso _TestCompileOptionAnchors is UnitTest
  """
  The anchoring options apply to every search of matches, split, replace,
  apply at an offset and a MatchIterator from an offset, and they anchor to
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
      let xxb = start.replace("aab", "x" where global = true)?
      h.assert_eq[String]("xxb", consume xxb, j)
      let b = Regex("b", jit, anchored)?
      h.assert_error({() ? => b.replace("ab", "x")? }, j)
      let ax = b.replace("ab", "x", 1)?
      h.assert_eq[String]("ax", consume ax, j)
      let runs = _Iterate(h, start.matches("aaba"), "aaba", j)?
      h.assert_array_eq[String](["0,1"; "1,2"], runs, j)
      h.assert_array_eq[String](
        [""; "a,b"], Regex(",", jit, anchored)?.split(",a,b")?, j)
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
        ["a,b"], Regex(",", jit, end_anchored)?.split("a,b,")?, j)

      let finish = Regex("a", jit, end_anchored)?
      _CheckJit(h, finish, jit)
      let last = _Iterate(h, finish.matches("aaa"), "aaa", j)?
      h.assert_array_eq[String](["2,3"], last, j)
      let aax = finish.replace("aaa", "X" where global = true)?
      h.assert_eq[String]("aaX", consume aax, j)

      let whole = Regex("\\d+", jit, both)?
      h.assert_true(whole == "123", j)
      h.assert_false(whole == "123abc", j)
      h.assert_false(whole == "abc123", j)
      h.assert_false(whole == "123\n", j)
      h.assert_true(Regex("\\d+", jit, anchored)? == "123abc", j)

      // RegexAnchored anchors at the offset where the search starts, and
      // RegexEndAnchored at the end of the subject, not at the start or end of
      // a line. The assert_eq and the last assert_true show that
      // RegexMultiline is active.
      let start_b = Regex("^b", jit, start_lines)?
      h.assert_false(start_b == "a\nb", j)
      h.assert_eq[USize](2, start_b("a\nb", 2)?.start_pos(), j)
      h.assert_false(Regex("a$", jit, end_lines)? == "a\nb", j)
      h.assert_true(Regex("^b", jit, end_lines)? == "a\nb", j)

      // With RegexAnchored, a MatchIterator's first search starts at its
      // offset.
      let from_one = MatchIterator(Regex("b", jit, anchored)?, "abb", 1)
      h.assert_array_eq[String](
        ["1,2"; "2,3"], _Iterate(h, from_one, "abb", j)?, j)
      let from_zero = MatchIterator(Regex("b", jit, anchored)?, "abb", 0)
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
      h.assert_false(caseless == "ABC", j)
      h.assert_true(caseless == "XYZ", j)
      let multiline =
        Regex("(?-m:^b)|^c", jit where options = [RegexMultiline])?
      h.assert_false(multiline == "a\nb", j)
      h.assert_true(multiline == "a\nc", j)
      let dotall = Regex("(?-s:a.b)|c.d", jit where options = [RegexDotAll])?
      h.assert_false(dotall == "a\nb", j)
      h.assert_true(dotall == "c\nd", j)
      // A setting at the end of a pattern has no effect.
      h.assert_false(Regex("a.b(?s)", jit)? == "a\nb", j)
      h.assert_true(Regex("(?s)a.b", jit)? == "a\nb", j)
      // (?i) in front of a start-of-pattern setting does not compile; the
      // option with a pattern that starts with the same setting does.
      h.assert_error({() ? => Regex("(?i)(*UCP)\\w+", jit)? }, j)
      h.assert_true(
        Regex("(*UCP)abc", jit where options = [RegexCaseless])? == "ABC", j)
      // (*UCP) can go in front of a pattern that starts with a setting.
      h.assert_true(Regex("(*UCP)(*CRLF)\\w$", jit)? == "é", j)
      // $ and \Z accept a newline at the end; \z does not.
      h.assert_true(Regex("abc$", jit)? == "abc\n", j)
      h.assert_true(Regex("\\Aabc\\Z", jit)? == "abc\n", j)
      h.assert_false(Regex("abc\\z", jit)? == "abc\n", j)
      // Caseless folds one character at a time, by Unicode rules.
      let strasse = Regex("straße", jit where options = [RegexCaseless])?
      h.assert_false(strasse == "STRASSE", j)
      h.assert_true(strasse == "STRAßE", j)
      h.assert_true(Regex("é", jit where options = [RegexCaseless])? == "É", j)
      let ascii_options: Array[RegexCompileOption] val =
        [RegexCaseless; RegexAnchored; RegexEndAnchored]
      let ascii = Regex("[a-z]+", jit, ascii_options)?
      h.assert_true(ascii == "\u212A", j)
      h.assert_true(ascii == "\u017F", j)
      let whole: Array[RegexCompileOption] val =
        [RegexAnchored; RegexEndAnchored]
      let both_cases = Regex("[A-Za-z]+", jit, whole)?
      h.assert_false(both_cases == "\u212A", j)
      h.assert_true(both_cases == "Kelvin", j)
      // RegexMultiline does not change \A, \Z or \z.
      let starts =
        Regex("\\Ab|a\\Z|a\\z", jit where options = [RegexMultiline])?
      h.assert_false(starts == "a\nb", j)
      h.assert_true(
        Regex("^b", jit where options = [RegexMultiline])? == "a\nb", j)
      // These patterns cannot turn off RegexAnchored or RegexEndAnchored. Each
      // control shows that the pattern matches without the option.
      let anchored: Array[RegexCompileOption] val = [RegexAnchored]
      let end_anchored: Array[RegexCompileOption] val = [RegexEndAnchored]
      for p in ["\\Ka"; "(?<=b)a"; "(*NO_START_OPT)a"; "x|a"].values() do
        h.assert_true(Regex(p, jit)? == "ba", p + " " + j)
        h.assert_false(Regex(p, jit, anchored)? == "ba", p + " " + j)
      end
      for p in ["a(*ACCEPT)b"; "a(?=b)"; "a\\K(?=b)"; "a|ab(*COMMIT)x"].values()
      do
        h.assert_true(Regex(p, jit)? == "ab", p + " " + j)
        h.assert_false(Regex(p, jit, end_anchored)? == "ab", p + " " + j)
      end
      // When (*ACCEPT) fires before the end of the subject, the match fails
      // at that start position. PCRE2's JIT gets this wrong; see
      // RegexEndAnchored.
      let accept = Regex("a*?b(*ACCEPT)|a*bc", jit, end_anchored)?
      h.assert_false(accept == "abc", j)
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
    h.assert_true(plain == "a")
    h.assert_true((consume no_jit) == "a")
    h.assert_true(caseless == "A")

class \nodoc\ iso _TestCompileOptionAnchorOracle is UnitTest
  """
  `RegexAnchored` gives the same results as `\G(?:...)` around the pattern,
  `RegexEndAnchored` the same as `(?:...)\z` around it, and both together the
  same as `\G(?:...)\z`, for `matches`, `split`, a `MatchIterator` from an
  offset, `apply` at an offset and a global `replace` at an offset.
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
            h.assert_array_eq[String](inline.split(s)?, option.split(s)?, what)
            var off: USize = 0
            while off <= s.size().min(2) do
              let at: String = what + " offset " + off.string()
              h.assert_eq[String](
                _Found(inline, s, off), _Found(option, s, off), at)
              h.assert_eq[String](
                _Replaced(inline, s, off), _Replaced(option, s, off), at)
              h.assert_array_eq[String](
                _Iterate(h, MatchIterator(inline, s, off), s, at)?,
                _Iterate(h, MatchIterator(option, s, off), s, at)?,
                at)
              h.assert_array_eq[String](
                inline.split(s, off)?, option.split(s, off)?, at)
              off = off + 1
            end
          end
        end
      end
    end

primitive \nodoc\ _Found
  """
  The positions of the match at `offset` as "start,end", or "none".
  """
  fun apply(r: Regex, subject: String, offset: USize): String =>
    try
      let m = r(subject, offset)?
      let found = m.start_pos().string() + "," + m.end_pos_exclusive().string()
      m.dispose()
      found
    else
      "none"
    end

primitive \nodoc\ _Replaced
  """
  The result of a global replace with "X" from `offset`, or "error".
  """
  fun apply(r: Regex, subject: String, offset: USize): String =>
    try r.replace(subject, "X", offset where global = true)? else "error" end

class \nodoc\ iso _TestIndex is UnitTest
  fun name(): String => "regex/Regex.index"

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      let named = Regex("(?<year>\\d+)-(?<month>\\d+)", jit)?
      _CheckJit(h, named, jit)
      h.assert_eq[USize](1, named.index("year")?, "year" + tag')
      h.assert_eq[USize](2, named.index("month")?, "month" + tag')
      let sliced = "year-month".trim(0, 4)
      h.assert_false(sliced.is_null_terminated(), "sliced not nul" + tag')
      h.assert_eq[USize](1, named.index(sliced)?, "trimmed" + tag')
      h.assert_error({() ? => named.index("missing")? }, "missing" + tag')
      h.assert_error({() ? => named.index("")? }, "empty" + tag')
      h.assert_error({() ? => named.index("year\0")? }, "trailing nul" + tag')
      h.assert_error(
        {() ? => named.index("year\0extra")? }, "embedded nul" + tag')

      let mixed = Regex("(\\d+)-(?<month>\\d+)-(\\d+)-(?<day>\\d+)", jit)?
      _CheckJit(h, mixed, jit)
      let month_idx = mixed.index("month")?
      let day_idx = mixed.index("day")?
      h.assert_eq[USize](2, month_idx, "mixed month" + tag')
      h.assert_eq[USize](4, day_idx, "mixed day" + tag')
      let m = mixed("2026-12-00-02")?
      h.assert_eq[String]("12", m(month_idx.u32())?, "apply month" + tag')
      h.assert_eq[String](
        m.find("month")?, m(month_idx.u32())?, "find month" + tag')
      h.assert_eq[String]("02", m(day_idx.u32())?, "apply day" + tag')
      h.assert_eq[String](m.find("day")?, m(day_idx.u32())?, "find day" + tag')
      m.dispose()

      let branch_reset = Regex("(?|(?<x>a)|(?<x>b))", jit)?
      _CheckJit(h, branch_reset, jit)
      h.assert_eq[USize](1, branch_reset.index("x")?, "branch reset" + tag')

      let unnamed = Regex("(\\d+)", jit)?
      _CheckJit(h, unnamed, jit)
      h.assert_error({() ? => unnamed.index("x")? }, "no named captures" + tag')

      let dup = Regex("(?J)(?<x>a)(?<y>b)|(?<x>c)", jit)?
      _CheckJit(h, dup, jit)
      h.assert_error({() ? => dup.index("x")? }, "duplicate name" + tag')
      h.assert_eq[USize](2, dup.index("y")?, "unique under (?J)" + tag')

      let disposed = Regex("(?<year>\\d+)", jit)?
      _CheckJit(h, disposed, jit)
      h.assert_eq[USize](1, disposed.index("year")?, "before dispose" + tag')
      disposed.dispose()
      h.assert_error({() ? => disposed.index("year")? }, "after dispose" + tag')
    end

class \nodoc\ iso _TestSplitDispose is UnitTest
  fun name(): String => "regex/Regex.split/dispose"

  fun apply(h: TestHelper) ? =>
    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()
      let r = Regex(",", jit)?
      _CheckJit(h, r, jit)
      h.assert_array_eq[String](["a"; "b"], r.split("a,b")?, "before" + tag')
      r.dispose()
      h.assert_error({() ? => r.split("a,b")? }, "non-empty" + tag')
      h.assert_error({() ? => r.split("")? }, "empty" + tag')
      h.assert_error({() ? => r.split("a,b", 5)? }, "past end" + tag')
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
        ["a"; "b"; "c"; "d"], opt.split("a,x,yb,,zc,x,yd")?, "optional" + tag')

      let keep = Regex("a\\Kb", jit)?
      _CheckJit(h, keep, jit)
      h.assert_array_eq[String](
        ["xa"; "ya"; "z"], keep.split("xabyabz")?, "keep" + tag')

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
      let parts: Array[String] val = comma.split(subject)?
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
  raises an error if match data allocation fails.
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
    h.assert_false(gctx.is_null(), "general context created")
    let cctx = @pcre2_compile_context_create_8(gctx)
    h.assert_false(cctx.is_null(), "compile context created")

    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()
      let r = Regex._create_with_ccontext(",", jit, cctx)?
      _CheckJit(h, r, jit)

      // Empty subject and past-end offset allocate no match data.
      stats.reset()
      h.assert_array_eq[String](Array[String], r.split("")?, "empty" + tag')
      h.assert_eq[USize](0, stats.allocs, "empty allocs" + tag')
      h.assert_eq[USize](0, stats.frees, "empty frees" + tag')

      stats.reset()
      h.assert_array_eq[String](
        Array[String], r.split("a,b", 5)?, "past end" + tag')
      h.assert_eq[USize](0, stats.allocs, "past end allocs" + tag')
      h.assert_eq[USize](0, stats.frees, "past end frees" + tag')

      // One match vs 50 matches perform the same O(1) allocation count and
      // free every allocation before split returns.
      stats.reset()
      h.assert_array_eq[String](["a"; "b"], r.split("a,b")?, "one" + tag')
      let one_allocs = stats.allocs
      h.assert_true(one_allocs > 0, "one allocs > 0" + tag')
      h.assert_eq[USize](one_allocs, stats.frees, "one freed" + tag')

      let fifty_tail: String = ("a," * 50) + "z"
      stats.reset()
      let parts_tail: Array[String] val = r.split(fifty_tail)?
      h.assert_eq[USize](51, parts_tail.size(), "fifty tail count" + tag')
      h.assert_eq[USize](one_allocs, stats.allocs, "fifty tail O(1)" + tag')
      h.assert_eq[USize](stats.allocs, stats.frees, "fifty tail freed" + tag')

      let fifty_end: String = "a," * 50
      stats.reset()
      let parts_end: Array[String] val = r.split(fifty_end)?
      h.assert_eq[USize](50, parts_end.size(), "fifty end count" + tag')
      h.assert_eq[USize](one_allocs, stats.allocs, "fifty end O(1)" + tag')
      h.assert_eq[USize](stats.allocs, stats.frees, "fifty end freed" + tag')

      // Allocation failure raises an error in both split and apply.
      stats.reset()
      stats.fail = true
      h.assert_error({() ? => r.split("a,b")? }, "split oom" + tag')
      h.assert_error({() ? => r("a,b")? }, "apply oom" + tag')
      stats.fail = false

      r.dispose()
    end

    @pcre2_compile_context_free_8(cctx)
    @pcre2_general_context_free_8(gctx)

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
      h.assert_true(escaped == "\\C", "escaped matches literal" + tag')
      h.assert_false(escaped == "é", "escaped rejects utf8" + tag')
      escaped.dispose()

      let quoted = Regex("\\Q\\C\\E", jit)?
      _CheckJit(h, quoted, jit)
      h.assert_true(quoted == "\\C", "quoted matches literal" + tag')
      h.assert_false(quoted == "é", "quoted rejects utf8" + tag')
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
      h.assert_true(r == "a", "eq match" + tag')
      h.assert_false(r == "b", "eq no match" + tag')
      h.assert_false(r != "a", "ne match" + tag')
      h.assert_true(r != "b", "ne no match" + tag')

      let m = r("ba")?
      h.assert_eq[String]("a", m(0)?, "apply text" + tag')
      h.assert_eq[USize](1, m.start_pos(), "apply pos" + tag')
      m.dispose()

      h.assert_array_eq[String](
        ["0,1"; "2,3"],
        _Iterate(h, r.matches("aba"), "aba", "matches" + tag')?,
        "matches" + tag')
      h.assert_array_eq[String](
        ["x"; "y"; "z"], r.split("xayaz")?, "split" + tag')
      let replaced = r.replace("aba", "x" where global = true)?
      h.assert_eq[String]("xbx", consume replaced, "replace" + tag')
      r.dispose()

      let caseless = Regex("(*NO_JIT)a", jit where options = [RegexCaseless])?
      h.assert_false(caseless._jit_active(), "caseless jit" + tag')
      h.assert_true(caseless == "A", "caseless match" + tag')
      caseless.dispose()

      let bsk = Regex._create_allow_lookaround_bsk("(*NO_JIT)(?=ab\\K)", jit)?
      h.assert_false(bsk._jit_active(), "bsk jit" + tag')
      h.assert_true(bsk == "ab", "bsk match" + tag')
      bsk.dispose()
    end

    let cctx = @pcre2_compile_context_create_8(Pointer[U8])
    h.assert_false(cctx.is_null(), "compile context created")
    try
      for jit in [true; false].values() do
        let tag': String = " jit=" + jit.string()
        let rc = Regex._create_with_ccontext("(*NO_JIT)a", jit, cctx)?
        h.assert_false(rc._jit_active(), "ccontext jit" + tag')
        h.assert_true(rc == "a", "ccontext match" + tag')
        rc.dispose()
      end
    else
      @pcre2_compile_context_free_8(cctx)
      error
    end
    @pcre2_compile_context_free_8(cctx)

class \nodoc\ iso _TestInvalidUtf8AndOffset is UnitTest
  """
  JIT and interpreter matching reject the same invalid UTF-8 subjects,
  out-of-range offsets, and mid-character offsets. `MatchIterator` and
  `Regex.split` match valid suffixes past an invalid prefix unless a lookbehind
  reads an invalid byte, and complete on 10,000 matches.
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
    let mid_tail = String.from_array(recover val [as U8: 0xA9; 'a'] end)
    let huge: USize = USize.max_value() / 2
    let many: String = "a," * 10_000

    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()

      let ra = Regex("a", jit)?
      _CheckJit(h, ra, jit)
      h.assert_false(ra == bad_ff_a_bytes, "eq invalid utf8" + tag')
      h.assert_true(ra != bad_ff_a_bytes, "ne invalid utf8" + tag')
      h.assert_error(
        {() ? => ra(bad_ff_a_bytes)? }, "apply invalid utf8" + tag')
      let bad_ff_matches =
        _Iterate(h, ra.matches(bad_ff_a), bad_ff_a, "matches bad" + tag')?
      h.assert_eq[USize](
        0, bad_ff_matches.size(), "matches invalid utf8" + tag')
      h.assert_array_eq[String](
        [bad_ff_a], ra.split(bad_ff_a)?, "split invalid utf8" + tag')

      h.assert_error({() ? => ra("ab", 3)? }, "apply past end" + tag')
      let past_matches =
        _Iterate(h, MatchIterator(ra, "ab", 100), "ab", "iter past" + tag')?
      h.assert_eq[USize](0, past_matches.size(), "iter past end" + tag')
      h.assert_array_eq[String](
        Array[String], ra.split("ab", 100)?, "split past end" + tag')

      h.assert_error({() ? => ra("éa", 1)? }, "apply mid char" + tag')
      let mid_matches =
        _Iterate(h, MatchIterator(ra, "éa", 1), "éa", "iter mid" + tag')?
      h.assert_eq[USize](0, mid_matches.size(), "iter mid char" + tag')
      h.assert_array_eq[String](
        [mid_tail], ra.split("éa", 1)?, "split mid char" + tag')
      ra.dispose()

      let rempty = Regex("", jit)?
      _CheckJit(h, rempty, jit)
      let at_end = rempty("ab", 2)?
      h.assert_eq[USize](2, at_end.start_pos(), "empty apply at size" + tag')
      at_end.dispose()
      let empty_at_end =
        _Iterate(h, MatchIterator(rempty, "ab", 2), "ab", "empty end" + tag')?
      h.assert_array_eq[String](
        ["2,2"], empty_at_end, "empty iter at size" + tag')
      h.assert_error({() ? => rempty("ab", 3)? }, "empty apply size+1" + tag')
      h.assert_error({() ? => rempty("ab", 100)? }, "empty apply 100" + tag')
      let empty_past =
        _Iterate(h, MatchIterator(rempty, "ab", 3), "ab", "empty +1" + tag')?
      h.assert_eq[USize](0, empty_past.size(), "empty iter size+1" + tag')
      let empty_100 =
        _Iterate(h, MatchIterator(rempty, "ab", 100), "ab", "empty 100" + tag')?
      h.assert_eq[USize](0, empty_100.size(), "empty iter 100" + tag')
      rempty.dispose()

      for p in ["(*UCP)\\w"; "\\X"].values() do
        let ru = Regex(p, jit)?
        _CheckJit(h, ru, jit)
        let what: String = p + tag'
        h.assert_false(ru == bad_f0_bytes, "eq f0 " + what)
        h.assert_error({() ? => ru(bad_f0_bytes)? }, "apply f0 " + what)
        let f0_matches =
          _Iterate(h, ru.matches(bad_f0), bad_f0, "matches f0 " + what)?
        h.assert_eq[USize](0, f0_matches.size(), "matches f0 " + what)
        h.assert_array_eq[String](
          [bad_f0], ru.split(bad_f0)?, "split f0 " + what)
        ru.dispose()
      end

      let rlb = Regex("(?<=.)", jit)?
      _CheckJit(h, rlb, jit)
      h.assert_error({() ? => rlb("ab", huge)? }, "apply huge offset" + tag')
      let huge_matches =
        _Iterate(h, MatchIterator(rlb, "ab", huge), "ab", "iter huge" + tag')?
      h.assert_eq[USize](0, huge_matches.size(), "iter huge offset" + tag')
      rlb.dispose()

      let comma = Regex(",", jit)?
      _CheckJit(h, comma, jit)
      let tail_matches =
        _Iterate(h, comma.matches(bad_tail), bad_tail, "matches tail" + tag')?
      h.assert_eq[USize](0, tail_matches.size(), "matches invalid tail" + tag')
      h.assert_array_eq[String](
        [bad_tail], comma.split(bad_tail)?, "split invalid tail" + tag')
      h.assert_array_eq[String](
        ["a"; "b"; "c"],
        comma.split(bad_prefix, 1)?,
        "split valid suffix" + tag')

      // Exercises multi-match iteration at scale without wall-clock assertions.
      let it_many = comma.matches(many)
      var count: USize = 0
      while it_many.has_next() do
        let m = it_many.next()?
        h.assert_eq[USize]((count * 2) + 1, m.start_pos(), "many pos" + tag')
        m.dispose()
        count = count + 1
      end
      h.assert_eq[USize](10_000, count, "many matches" + tag')
      let parts: Array[String] val = comma.split(many)?
      h.assert_eq[USize](10_000, parts.size(), "many split" + tag')
      for part in parts.values() do
        h.assert_eq[String]("a", part, "many piece" + tag')
      end
      comma.dispose()

      let ralpha = Regex("[a-z]", jit)?
      _CheckJit(h, ralpha, jit)
      let suffix_matches =
        _Iterate(
          h, MatchIterator(ralpha, bad_prefix, 1), bad_prefix, "suffix" + tag')?
      h.assert_array_eq[String](
        ["1,2"; "3,4"; "5,6"], suffix_matches, "iter valid suffix" + tag')
      ralpha.dispose()

      let rlb_ab = Regex("(?<=.)[ab]", jit)?
      _CheckJit(h, rlb_ab, jit)
      h.assert_error(
        {() ? => rlb_ab(bad_prefix, 1)? }, "lb reaches invalid apply" + tag')
      let lb_bad_matches =
        _Iterate(
          h, MatchIterator(rlb_ab, bad_prefix, 1), bad_prefix, "lb bad" + tag')?
      h.assert_eq[USize](
        0, lb_bad_matches.size(), "lb reaches invalid iter" + tag')
      h.assert_array_eq[String](
        ["a,b,c"], rlb_ab.split(bad_prefix, 1)?, "lb bad split" + tag')
      let lb_ok_matches =
        _Iterate(
          h,
          MatchIterator(rlb_ab, bad_prefix2, 2),
          bad_prefix2,
          "lb ok" + tag')?
      h.assert_array_eq[String](
        ["2,3"; "4,5"], lb_ok_matches, "lb skips invalid iter" + tag')
      rlb_ab.dispose()

      let rlb_comma = Regex("(?<=.),", jit)?
      _CheckJit(h, rlb_comma, jit)
      h.assert_array_eq[String](
        ["a"; "b"; "c"],
        rlb_comma.split(bad_prefix2, 2)?,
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
      h.assert_true(r == subj, "eq match" + tag')
      h.assert_false(r != subj, "ne match" + tag')

      let m = r(subj)?
      h.assert_eq[String](subj, m(0)?, "apply whole" + tag')
      h.assert_eq[String]("a", m(1)?, "apply group 1" + tag')
      m.dispose()

      let two_matches = _Iterate(h, r.matches(two), two, "matches" + tag')?
      h.assert_array_eq[String](
        ["0,1601"; "1601,3202"], two_matches, "matches" + tag')
      h.assert_array_eq[String](
        ["x"; "y"; "z"], r.split(delimited)?, "split" + tag')

      let shrunk = r.replace(subj, "X")?
      h.assert_eq[String]("X", consume shrunk, "replace shrink" + tag')
      let expanded = r.replace(subj, expand_val)?
      h.assert_eq[String](expand_val, consume expanded, "replace expand" + tag')
      let global_shrunk = r.replace(two, "X" where global = true)?
      h.assert_eq[String]("XX", consume global_shrunk, "replace global" + tag')
      let global_self = r.replace(subj, "$0" where global = true)?
      h.assert_eq[String](subj, consume global_self, "replace $0" + tag')
      let match_then_nomatch = r.replace("c" + bad, "X" where global = true)?
      h.assert_eq[String](
        "X" + bad, consume match_then_nomatch, "replace match+nomatch" + tag')
      let grow_then_limit =
        r.replace("c" + subj, expand_val where global = true)?
      h.assert_eq[String](
        expand_two, consume grow_then_limit, "replace grow then limit" + tag')
      r.dispose()

      let nullable = Regex("|(a|b)*c", jit)?
      _CheckJit(h, nullable, jit)
      let null_matches =
        _Iterate(h, nullable.matches(subj), subj, "nullable matches" + tag')?
      h.assert_array_eq[String](
        ["0,0"; "0,1601"; "1601,1601"], null_matches, "nullable matches" + tag')
      h.assert_array_eq[String](
        ["x"; "y"],
        nullable.split(nullable_split_subj)?,
        "nullable split" + tag')
      let null_replaced = nullable.replace(subj, "X" where global = true)?
      h.assert_eq[String]("XXX", consume null_replaced, "nullable repl" + tag')
      nullable.dispose()

      let nomatch = Regex("^(a|b)*$", jit)?
      _CheckJit(h, nomatch, jit)
      h.assert_true(nomatch == a1600, "nomatch control" + tag')
      h.assert_false(nomatch == bad, "nomatch eq" + tag')
      h.assert_true(nomatch != bad, "nomatch ne" + tag')
      h.assert_error({() ? => nomatch(bad)? }, "nomatch apply" + tag')
      let no_matches =
        _Iterate(h, nomatch.matches(bad), bad, "nomatch matches" + tag')?
      h.assert_eq[USize](0, no_matches.size(), "nomatch matches" + tag')
      h.assert_array_eq[String](
        [bad], nomatch.split(bad)?, "nomatch split" + tag')
      h.assert_error(
        {() ? => nomatch.replace(bad, "X")? }, "nomatch replace" + tag')
      h.assert_error(
        {() ? => nomatch.replace(bad, "X" where global = true)? },
        "nomatch global replace" + tag')
      nomatch.dispose()

      let words = Regex("^(\\w+\\s?)*$", jit)?
      _CheckJit(h, words, jit)
      h.assert_true(words == words_text, "words match" + tag')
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
  across all PCRE2 versions, handles backreferences, buffer growth, offsets,
  `Array[U8]`, and error paths, and frees every PCRE2 allocation.
  """
  fun name(): String => "regex/Regex.replace/global-consistency"

  fun _oracle_replace(r: Regex box, subject: String): String =>
    let it = r.matches(subject)
    if not it.has_next() then
      return "error"
    end
    let out = recover trn String(subject.size()) end
    var copy_from: USize = 0
    for m in it do
      let start = m.start_pos()
      let finish = m.end_pos_exclusive()
      m.dispose()
      out.append(subject, copy_from, start - copy_from)
      out.append("X")
      copy_from = finish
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
    let got = r.replace(subject, "X" where global = true)?
    let msg: String = pattern + " / " + subject + " jit=" + jit.string()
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
    let r = Regex(pattern, jit)?
    _CheckJit(h, r, jit)
    let supported =
      try
        r.replace(subject, replacement)?
        true
      else
        false
      end
    if supported then
      let got = r.replace(subject, replacement where global = true)?
      h.assert_eq[String](expected_global, consume got, label')
    else
      h.assert_error(
        {() ? => r.replace(subject, replacement where global = true)? },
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
        r_word.replace("hi yo", "[$1:${w}:$$:$0]" where global = true)?
      h.assert_eq[String](
        "[hi:hi:$:hi] [yo:yo:$:yo]", consume expanded, "backrefs" + tag')
      let emptied = r_word.replace("hi yo", "" where global = true)?
      h.assert_eq[String](" ", consume emptied, "empty repl" + tag')

      let s64: String = "a" * 64
      let s70: String = "b" * 70
      let s100: String = "c" * 100
      let s127: String = "d" * 127
      let s130: String = "e" * 130
      let r_lit = Regex("x", jit)?
      _CheckJit(h, r_lit, jit)
      let lit64 = r_lit.replace("x,x", s64 where global = true)?
      h.assert_eq[String](s64 + "," + s64, consume lit64, "lit64" + tag')
      let lit100 = r_lit.replace("x,x", s100 where global = true)?
      h.assert_eq[String](s100 + "," + s100, consume lit100, "lit100" + tag')
      r_lit.dispose()

      let r_cap = Regex("([a-z]+)", jit)?
      _CheckJit(h, r_cap, jit)
      let exp64 = r_cap.replace(s64, "$1" where global = true)?
      h.assert_eq[String](s64, consume exp64, "exp64" + tag')
      let exp_grow =
        r_cap.replace(s70 + "," + s127, "$1" where global = true)?
      h.assert_eq[String](s70 + "," + s127, consume exp_grow, "exp127" + tag')
      let exp_grow2 =
        r_cap.replace(s70 + "," + s130, "$1" where global = true)?
      h.assert_eq[String](s70 + "," + s130, consume exp_grow2, "exp130" + tag')
      let exp_shrink =
        r_cap.replace(s127 + ",z", "$1" where global = true)?
      h.assert_eq[String](s127 + ",z", consume exp_shrink, "shrink" + tag')
      let exp300 = r_cap.replace(s100, "$1$1$1" where global = true)?
      h.assert_eq[String](s100 + s100 + s100, consume exp300, "exp300" + tag')
      r_cap.dispose()

      let r_shrink0 = Regex("(a*)b", jit)?
      _CheckJit(h, r_shrink0, jit)
      let shrink0 = r_shrink0.replace("aaab,b", "$1" where global = true)?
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
      h.assert_error(
        {() ? => r_unset.replace("a", "$1" where global = true)? },
        "unset cap 1st" + tag')
      h.assert_error(
        {() ? => r_unset.replace("ba", "$1" where global = true)? },
        "unset cap 2nd" + tag')
      r_unset.dispose()

      let subj_arr: Array[U8] val = "hi yo".array()
      let got_arr =
        r_word.replace[Array[U8] iso](subj_arr, "X" where global = true)?
      h.assert_array_eq[U8](
        "X X".array(), consume got_arr, "array out" + tag')
      r_word.dispose()

      let r_a = Regex("a", jit)?
      _CheckJit(h, r_a, jit)
      let off2 = r_a.replace("aaa", "X", 2 where global = true)?
      h.assert_eq[String]("aaX", consume off2, "offset 2" + tag')
      h.assert_error(
        {() ? => r_a.replace("aaa", "X", 4 where global = true)? },
        "offset 4" + tag')
      h.assert_error(
        {() ? => r_a.replace("éa", "X", 1 where global = true)? },
        "mid utf8 offset" + tag')

      h.assert_error(
        {() ? => r_a.replace("bbb", "X" where global = true)? },
        "nomatch" + tag')
      h.assert_error(
        {() ? => r_a.replace("a" + bad_utf8, "X" where global = true)? },
        "bad subject utf8 tail" + tag')
      h.assert_error(
        {() ? => r_a.replace(bad_utf8 + "a", "X" where global = true)? },
        "bad subject utf8 head" + tag')
      h.assert_error(
        {() ? => r_a.replace("aaa", bad_utf8 where global = true)? },
        "bad value utf8" + tag')
      h.assert_error(
        {() ? => r_a.replace("aaa", "${bad" where global = true)? },
        "bad $ syntax" + tag')
      r_a.dispose()
      h.assert_error(
        {() ? => r_a.replace("aaa", "X" where global = true)? },
        "disposed" + tag')

      let r_astar = Regex("a*", jit)?
      _CheckJit(h, r_astar, jit)
      let off_end = r_astar.replace("aaa", "X", 3 where global = true)?
      h.assert_eq[String]("aaaX", consume off_end, "offset end" + tag')
      r_astar.dispose()

      // Match error on 2nd match aborts global replace instead of truncating.
      let r_lim = Regex("(*LIMIT_MATCH=10)x|(?:a+)+b", jit)?
      _CheckJit(h, r_lim, jit)
      let lim_subj = "x aaaaaaaaaaaaaaaac"
      let single_ok = r_lim.replace(lim_subj, "X")?
      h.assert_eq[String](
        "X aaaaaaaaaaaaaaaac", consume single_ok, "limit single" + tag')
      h.assert_error(
        {() ? => r_lim.replace(lim_subj, "X" where global = true)? },
        "limit 2nd match" + tag')
      r_lim.dispose()

      let r_bsk_ok = Regex._create_allow_lookaround_bsk("(?=a\\Kb)a", jit)?
      _CheckJit(h, r_bsk_ok, jit)
      let bsk_out = r_bsk_ok.replace("ab", "X" where global = true)?
      h.assert_eq[String]("aXb", consume bsk_out, "bsk ok" + tag')
      r_bsk_ok.dispose()

      let r_bsk_rev = Regex._create_allow_lookaround_bsk("(?=ab\\K)a", jit)?
      _CheckJit(h, r_bsk_rev, jit)
      h.assert_error(
        {() ? => r_bsk_rev.replace("ab", "X" where global = true)? },
        "bsk start > end" + tag')
      r_bsk_rev.dispose()

      let r_bsk_lb = Regex._create_allow_lookaround_bsk("(?<=\\Ka)a", jit)?
      _CheckJit(h, r_bsk_lb, jit)
      h.assert_error(
        {() ? => r_bsk_lb.replace("aaa", "X" where global = true)? },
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
          let actual =
            try
              ro.replace(s, "X" where global = true)?
            else
              "error"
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
    for jit in [true; false].values() do
      let tag': String = " jit=" + jit.string()
      try
        let ra = Regex._create_with_ccontext(",", jit, cctx)?
        try
          _CheckJit(h, ra, jit)

          stats.reset()
          let one = ra.replace("a,b", ";" where global = true)?
          h.assert_eq[String]("a;b", consume one, "alloc one" + tag')
          let one_allocs = stats.allocs
          h.assert_true(one_allocs > 0, "alloc one > 0" + tag')
          h.assert_eq[USize](one_allocs, stats.frees, "alloc one freed" + tag')

          stats.reset()
          let fifty = ra.replace("a," * 50, ";" where global = true)?
          h.assert_eq[String]("a;" * 50, consume fifty, "alloc fifty" + tag')
          h.assert_eq[USize](
            stats.allocs, stats.frees, "alloc fifty freed" + tag')

          stats.reset()
          h.assert_error(
            {() ? => ra.replace("no commas", ";" where global = true)? },
            "alloc nomatch" + tag')
          h.assert_eq[USize](stats.allocs, stats.frees, "nomatch freed" + tag')

          stats.reset()
          h.assert_error(
            {() ? => ra.replace(bad_utf8 + ",", ";" where global = true)? },
            "alloc bad utf8" + tag')
          h.assert_eq[USize](stats.allocs, stats.frees, "bad utf8 freed" + tag')

          stats.reset()
          h.assert_error(
            {() ? => ra.replace("a,b", "${bad" where global = true)? },
            "alloc bad repl" + tag')
          h.assert_eq[USize](stats.allocs, stats.frees, "bad repl freed" + tag')

          var fail_idx: USize = 0
          while fail_idx < one_allocs do
            stats.reset()
            stats.fail_at = fail_idx
            let oom_tag: String = "oom@" + fail_idx.string() + tag'
            h.assert_error(
              {() ? => ra.replace("a,b", ";" where global = true)? }, oom_tag)
            stats.fail_at = None
            h.assert_eq[USize](stats.allocs, stats.frees, oom_tag + " freed")
            fail_idx = fail_idx + 1
          end
        else
          alloc_ok = false
        end
        ra.dispose()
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
      h.assert_true(r_opt == payload, "anchored match: " + payload)
      h.assert_false(r_opt == "anything", "anchored reject anything")
      h.assert_false(r_opt == (payload + "\n"), "anchored reject newline")
      r_opt.dispose()

      for jit in [true; false].values() do
        let r = Regex("\\A" + escaped + "\\z", jit)?
        _CheckJit(h, r, jit)
        h.assert_true(r == payload, "jit match: " + payload)
        h.assert_false(r == "anything", "jit reject anything")
        h.assert_false(r == (payload + "\n"), "jit reject newline")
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
          r_opt == subj, "ASCII opt match " + code.string() + " " + mode)
        h.assert_false(
          r_opt == other, "ASCII opt reject " + code.string() + " " + mode)
        r_opt.dispose()

        for jit in [true; false].values() do
          let r = Regex(mode + "\\A" + escaped + "\\z", jit)?
          _CheckJit(h, r, jit)
          h.assert_true(
            r == subj, "ASCII jit match " + code.string() + " " + mode)
          h.assert_false(
            r == other, "ASCII jit reject " + code.string() + " " + mode)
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
          h.assert_true(r == s, "NUL match")
          h.assert_false(r == bad, "NUL reject")
          r.dispose()
        end
        if has_nul_verb then
          let rn = Regex("(*NUL)(?x)\\A" + escaped + "\\z", jit)?
          _CheckJit(h, rn, jit)
          h.assert_true(rn == s, "(*NUL) match")
          h.assert_false(rn == bad, "(*NUL) reject")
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
        h.assert_true(r_opt == u, "Unicode opt match " + mode)
        h.assert_false(r_opt == "x", "Unicode opt reject x " + mode)
        r_opt.dispose()

        for jit in [true; false].values() do
          let r = Regex(mode + "\\A" + escaped + "\\z", jit)?
          _CheckJit(h, r, jit)
          h.assert_true(r == u, "Unicode match " + mode)
          h.assert_false(r == "x", "Unicode reject x " + mode)
          r.dispose()
        end
      end
      let r_ci =
        Regex(
          escaped
          where options = [RegexCaseless; RegexAnchored; RegexEndAnchored])?
      h.assert_true(r_ci == u, "Unicode caseless match")
      h.assert_false(r_ci == "x", "Unicode caseless reject x")
      r_ci.dispose()
    end

    let r_ucase =
      Regex(
        RegexEscape.pattern("\u00E9")
        where options = [RegexCaseless; RegexAnchored; RegexEndAnchored])?
    h.assert_true(r_ucase == "\u00C9", "Unicode caseless folds e-acute")
    h.assert_false(r_ucase == "e", "Unicode caseless rejects plain e")
    r_ucase.dispose()

    for jit in [true; false].values() do
      let r_ucase_jit =
        Regex(
          "\\A" + RegexEscape.pattern("\u00E9") + "\\z",
          jit
          where options = [RegexCaseless])?
      _CheckJit(h, r_ucase_jit, jit)
      h.assert_true(r_ucase_jit == "\u00C9", "Unicode caseless jit match")
      h.assert_false(r_ucase_jit == "e", "Unicode caseless jit reject")
      r_ucase_jit.dispose()

      let r_ls =
        Regex("(?x)\\Aa" + RegexEscape.pattern("\u2028") + "b\\z", jit)?
      _CheckJit(h, r_ls, jit)
      h.assert_true(r_ls == "a\u2028b", "(?x) U+2028 matches literal")
      h.assert_false(r_ls == "ab", "(?x) U+2028 must not skip U+2028")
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
    h.assert_true(r_empty_opt == "", "empty opt matches empty")
    h.assert_false(r_empty_opt == "a", "empty opt rejects a")
    r_empty_opt.dispose()
    for jit in [true; false].values() do
      let r_empty = Regex("\\A" + empty_esc + "\\z", jit)?
      _CheckJit(h, r_empty, jit)
      h.assert_true(r_empty == "", "empty jit matches empty")
      h.assert_false(r_empty == "a", "empty jit rejects a")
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
    h.assert_true(r_all_opts == "^hello.world$\nline2", "all options match")
    h.assert_false(r_all_opts == "hello.world\nline2", "all options anchors")
    h.assert_false(r_all_opts == "^helloXworld$\nline2", "all options dot")
    r_all_opts.dispose()

    for jit in [true; false].values() do
      let r_opts_jit =
        Regex(
          "\\A" + all_opts_lit + "\\z",
          jit
          where options = [RegexCaseless; RegexMultiline; RegexDotAll])?
      _CheckJit(h, r_opts_jit, jit)
      h.assert_true(r_opts_jit == "^hello.world$\nline2", "opts jit match")
      h.assert_false(r_opts_jit == "hello.world\nline2", "opts jit anchors")
      h.assert_false(r_opts_jit == "^helloXworld$\nline2", "opts jit dot")
      r_opts_jit.dispose()
    end

    let r_pref = Regex("\\A" + RegexEscape.pattern("foo.bar:") + "\\d+\\z")?
    h.assert_true(r_pref == "foo.bar:42", "prefix+digits match")
    h.assert_false(r_pref == "fooXbar:42", "prefix+digits literal dot")
    r_pref.dispose()

    let alts = [RegexEscape.pattern("a+b"); RegexEscape.pattern("c*d")]
    let r_alt =
      Regex(
        "|".join(alts.values())
        where options = [RegexAnchored; RegexEndAnchored])?
    h.assert_true(r_alt == "a+b", "alt 1")
    h.assert_true(r_alt == "c*d", "alt 2")
    h.assert_false(r_alt == "aaab", "alt literal +")
    r_alt.dispose()

    let r_quant =
      Regex(
        "(?:" + RegexEscape.pattern("a.b") + ")+"
        where options = [RegexAnchored; RegexEndAnchored])?
    h.assert_true(r_quant == "a.ba.b", "grouped quantifier")
    h.assert_false(r_quant == "a.bb", "grouped quantifier rejects a.bb")
    r_quant.dispose()

    let r_backref = Regex("\\A(a)\\g{1}" + RegexEscape.pattern("0") + "\\z")?
    h.assert_true(r_backref == "aa0", "\\g{1} + escaped digit")
    h.assert_false(r_backref == "a\x08", "\\g{1} does not form \\10")
    r_backref.dispose()

    let r_trail_bs = Regex("\\A" + RegexEscape.pattern("a\\") + "$")?
    h.assert_true(r_trail_bs == "a\\", "trailing backslash matches a\\")
    h.assert_false(r_trail_bs == "a$", "trailing backslash rejects a$")
    h.assert_false(r_trail_bs == "a\\$", "trailing backslash rejects a\\$")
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
      h.assert_true(r_opt == s, "opt match failed in " + mode)
      h.assert_false(r_opt == longer, "opt matched longer in " + mode)
      for mutated in mutations.values() do
        h.assert_false(r_opt == mutated, "opt matched mutated in " + mode)
      end
      r_opt.dispose()

      for jit in [true; false].values() do
        let r = Regex(mode + "\\A" + escaped + "\\z", jit)?
        _CheckJit(h, r, jit)
        h.assert_true(r == s, "jit match failed in " + mode)
        h.assert_false(r == longer, "jit matched longer in " + mode)
        for mutated in mutations.values() do
          h.assert_false(r == mutated, "jit matched mutated in " + mode)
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
      let ma1 = r1("xaaa")?
      _check_live(h, ma1, "apply match-dispose" + tag')?
      ma1.dispose()
      h.assert_true(ma1._disposed(), "apply match disposed" + tag')
      _check_unavailable(h, ma1, "apply match-dispose" + tag')

      let mi1 = r1.matches("xaaa").next()?
      _check_live(h, mi1, "iter match-dispose" + tag')?
      mi1.dispose()
      h.assert_true(mi1._disposed(), "iter match disposed" + tag')
      _check_unavailable(h, mi1, "iter match-dispose" + tag')
      r1.dispose()

      let r2 = Regex("(?<n>a+)(b)?", jit)?
      _CheckJit(h, r2, jit)
      let ma2 = r2("xaaa")?
      let mi2 = r2.matches("xaaa").next()?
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
      let me1 = r3("a")?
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

      let me2 = r3("a")?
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
  var _churn_sink: USize = 0

  new create(h: TestHelper) =>
    _h = h
    _next_mode()

  fun _tag(): String =>
    " jit=" + _jit.string()

  fun ref _allocate_garbage() =>
    var i: USize = 0
    while i < 256 do
      let buf = Array[U8].init(i.u8(), 1024)
      _churn_sink = _churn_sink + buf.size()
      i = i + 1
    end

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

      _m_apply = r1("xaaa")?
      _m_iter = r2.matches("xaaa").next()?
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

      _churn_for_canary(0)
    else
      _fail("setup failed" + _tag())
    end

  be _churn_for_canary(attempt: USize) =>
    try
      if _canary_stats.frees == _canary_stats.allocs then
        _verify_kept()?
        return
      end
      if attempt >= 64 then
        _fail("canary Regex was not finalized" + _tag())
        return
      end
      _allocate_garbage()
      _churn_for_canary(attempt + 1)
    else
      _fail("verify kept failed" + _tag())
    end

  fun ref _verify_kept() ? =>
    let ok =
      _h.assert_eq[USize](
        _kept_frees_before_gc,
        _kept_stats.frees,
        "kept Regex freed while Match alive" + _tag())
    if not ok then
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
    _churn_for_release(0)

  be _churn_for_release(attempt: USize) =>
    if _kept_stats.frees == _kept_stats.allocs then
      _cleanup_contexts()
      _next_mode()
      return
    end
    if attempt >= 64 then
      _fail("kept Regex not finalized after Match dropped" + _tag())
      return
    end
    _allocate_garbage()
    _churn_for_release(attempt + 1)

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
