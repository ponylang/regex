// in your code this `use` statement would be:
// use "regex"
use "../../regex"

actor Main
  new create(env: Env) =>
    // Match untrusted text literally, including metacharacters and `\E`.
    // Wrapping untrusted text in `\Q...\E` would break on `\E|.*`.
    try
      let untrusted = "secret\\E|.*"
      let exact =
        Regex(
          RegexEscape.pattern(untrusted)
          where options = [RegexAnchored; RegexEndAnchored])?
      match \exhaustive\ exact.has_match(untrusted)
      | let ok: Bool => env.out.print("matches itself: " + ok.string())
      | let _: RegexMatchError => env.out.print("match error")
      end
      match \exhaustive\ exact.has_match("anything")
      | let ok: Bool => env.out.print("matches anything: " + ok.string())
      | let _: RegexMatchError => env.out.print("match error")
      end
    end

    // Case-insensitive literal search works with RegexCaseless.
    try
      let query = "C++ (v2.0)"
      let search =
        Regex(RegexEscape.pattern(query) where options = [RegexCaseless])?
      match \exhaustive\ search.has_match("Using c++ (V2.0) today")
      | let ok: Bool => env.out.print("found query: " + ok.string())
      | let _: RegexMatchError => env.out.print("match error")
      end
    end

    // Embed literal text inside a larger pattern and inside a `(?x)` pattern.
    try
      let prefix = "item[a.b]#1 "
      let r = Regex("\\A" + RegexEscape.pattern(prefix) + "\\d+\\z")?
      match \exhaustive\ r.has_match("item[a.b]#1 42")
      | let ok: Bool => env.out.print("matches prefixed id: " + ok.string())
      | let _: RegexMatchError => env.out.print("match error")
      end

      let extended =
        Regex("(?x) \\A " + RegexEscape.pattern(prefix) + " (\\d+) \\z")?
      match \exhaustive\ extended("item[a.b]#1 99")
      | let m: Match =>
        try env.out.print("extended capture: " + m(1)?) end
        m.dispose()
      | RegexNoMatch => None
      | let _: RegexMatchError => env.out.print("match error")
      end
    end

    // Wrap a non-empty escaped literal in `(?:...)` before quantifying it.
    try
      let unit = "a.b"
      if unit.size() > 0 then
        let repeated =
          Regex(
            "(?:" + RegexEscape.pattern(unit) + ")+"
            where options = [RegexAnchored; RegexEndAnchored])?
        match \exhaustive\ repeated.has_match("a.ba.b")
        | let ok: Bool => env.out.print("matches a.ba.b: " + ok.string())
        | let _: RegexMatchError => env.out.print("match error")
        end
        match \exhaustive\ repeated.has_match("a.bb")
        | let ok: Bool => env.out.print("matches a.bb: " + ok.string())
        | let _: RegexMatchError => env.out.print("match error")
        end
      end
    end
