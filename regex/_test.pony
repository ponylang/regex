use "pony_test"

use @pcre2_config_8[I32](what: U32, where_to: Pointer[U32] tag)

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

primitive \nodoc\ _JitAvailable
  fun apply(): Bool =>
    var v: U32 = 0
    @pcre2_config_8(U32(1), addressof v) // PCRE2_CONFIG_JIT
    v == 1

primitive \nodoc\ _CheckJit
  fun apply(h: TestHelper, r: Regex box, jit: Bool) =>
    if _JitAvailable() then
      h.assert_eq[Bool](
        jit, r._jit_active(), "JIT state for jit=" + jit.string())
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
        got.push(m.start_pos().string() + "," +
          (m.start_pos() + m(0)?.size()).string())
        m.dispose()
      end
      h.assert_array_eq[String](
        ["0,0"; "1,1"; "2,2"; "2,3"; "3,3"; "4,4"], got, j)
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
      r1.dispose()
      h.assert_false(it1.has_next(), j)
      h.assert_false(try it1.next()?; true else false end, j)

      // Dispose in the middle of iteration.
      let r2 = Regex("a", jit)?
      _CheckJit(h, r2, jit)
      let it2 = r2.matches("aaa")
      h.assert_eq[USize](0, it2.next()?.start_pos(), j)
      h.assert_true(it2.has_next(), j)
      r2.dispose()
      h.assert_false(it2.has_next(), j)
      h.assert_false(try it2.next()?; true else false end, j)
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
