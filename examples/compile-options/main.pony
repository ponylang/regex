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
        env.out.print(
          input.clone() .> replace("\n", "\\n") + " is a number: " +
          (number == input).string())
      end
    end

    // Find every line that is a heading. With RegexMultiline, `^` and `$`
    // match at the start and end of each line.
    try
      let text = "# Intro\nSome text.\n# Usage\nMore text."
      let heading = Regex("^# (.*)$" where options = [RegexMultiline])?
      for m in heading.matches(text) do
        env.out.print("heading: " + m(1)?)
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
      env.out.print("found Pony: " + (search == "I like Pony").string())
    end

    // Break the subject into tokens. With RegexAnchored, each match must start
    // where the previous one ended, so no text lies between two matches.
    // Iteration stops at the first offset where no match starts, so compare
    // the end of the last match with the size of the subject.
    try
      let subject = "x = 42 + y"
      let token = Regex("\\s*(\\w+|[=+])\\s*" where options = [RegexAnchored])?
      var consumed: USize = 0
      for m in token.matches(subject) do
        env.out.print("token: " + m(1)?)
        consumed = m.end_pos_exclusive()
      end
      env.out.print(
        "whole subject consumed: " + (consumed == subject.size()).string())
    end
