// in your code this `use` statement would be:
// use "regex"
use "../../regex"

actor Main
  new create(env: Env) =>
    // Require that the whole subject is a number. `^\d+$` would also accept
    // "42\n", because `$` matches before a newline at the end.
    try
      let number =
        Regex("\\d+" where options = [RegexAnchored; RegexEndAnchored])?
      for input in ["42"; "42\n"; "x42"].values() do
        let label = input.clone() .> replace("\n", "\\n")
        match \exhaustive\ number.has_match(input)
        | let matched: Bool =>
          env.out.print(consume label + " is a number: " + matched.string())
        | let _: RegexMatchError =>
          env.out.print(consume label + ": match error")
        end
      end
    end

    // Find every line that is a heading. With RegexMultiline, `^` and `$`
    // match at the start and end of each line.
    try
      let text = "# Intro\nSome text.\n# Usage\nMore text."
      let heading = Regex("^# (.*)$" where options = [RegexMultiline])?
      for item in heading.matches(text) do
        match \exhaustive\ item
        | let m: Match =>
          try env.out.print("heading: " + m(1)?) end
          m.dispose()
        | let _: RegexMatchError =>
          env.out.print("heading search failed")
          break
        end
      end
    end

    // Choose options at run time, for example from command-line flags. The
    // pattern itself does not change. Regex.create takes the options as val.
    // To build them from several flags, create the array inside recover val.
    let ignore_case = true
    let multiline = false
    try
      let options: Array[RegexCompileOption] val =
        recover val
          let o = Array[RegexCompileOption]
          if ignore_case then o.push(RegexCaseless) end
          if multiline then o.push(RegexMultiline) end
          o
        end
      let search = Regex("pony" where options = options)?
      match \exhaustive\ search.has_match("I like Pony")
      | let found: Bool =>
        env.out.print("found Pony: " + found.string())
      | let _: RegexMatchError =>
        env.out.print("search failed")
      end
    end

    // Break the subject into tokens. With RegexAnchored, each match must start
    // where the previous one ended, so no text lies between two matches.
    // Iteration stops at the first offset where no match starts, so compare
    // the end of the last match with the size of the subject.
    try
      let subject = "x = 42 + y"
      let token = Regex("\\s*(\\w+|[=+])\\s*" where options = [RegexAnchored])?
      var consumed: USize = 0
      var failed = false
      for item in token.matches(subject) do
        match \exhaustive\ item
        | let m: Match =>
          try env.out.print("token: " + m(1)?) end
          consumed = m.end_pos_exclusive()
          m.dispose()
        | let _: RegexMatchError =>
          env.out.print("tokenization failed")
          failed = true
          break
        end
      end
      if not failed then
        env.out.print(
          "whole subject consumed: " + (consumed == subject.size()).string())
      end
    end
