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
      env.out.print("matches itself: " + (exact == untrusted).string())
      env.out.print("matches anything: " + (exact == "anything").string())
    end

    // Case-insensitive literal search works with RegexCaseless.
    try
      let query = "C++ (v2.0)"
      let search =
        Regex(RegexEscape.pattern(query) where options = [RegexCaseless])?
      env.out.print(
        "found query: " + (search == "Using c++ (V2.0) today").string())
    end

    // Embed literal text inside a larger pattern and inside a `(?x)` pattern.
    try
      let prefix = "item[a.b]#1 "
      let r = Regex("\\A" + RegexEscape.pattern(prefix) + "\\d+\\z")?
      env.out.print("matches prefixed id: " + (r == "item[a.b]#1 42").string())

      let extended =
        Regex("(?x) \\A " + RegexEscape.pattern(prefix) + " (\\d+) \\z")?
      let m = extended("item[a.b]#1 99")?
      env.out.print("extended capture: " + m(1)?)
    end

    // Wrap a non-empty escaped literal in `(?:...)` before quantifying it.
    try
      let unit = "a.b"
      if unit.size() > 0 then
        let repeated =
          Regex(
            "(?:" + RegexEscape.pattern(unit) + ")+"
            where options = [RegexAnchored; RegexEndAnchored])?
        env.out.print("matches a.ba.b: " + (repeated == "a.ba.b").string())
        env.out.print("matches a.bb: " + (repeated == "a.bb").string())
      end
    end
