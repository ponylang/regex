// in your code this `use` statement would be:
// use "regex"
use "../../regex"

actor Main
  new create(env: Env) =>
    try
      let r = Regex("\\d+")?

      match \exhaustive\ r.has_match("1234")
      | true => env.out.print("1234 is a series of numbers")
      | false => None
      | let _: RegexMatchError => env.out.print("match error")
      end

      match \exhaustive\ r.has_match("Not a number")
      | false => env.out.print("'Not a number' is not a series of numbers")
      | true => None
      | let _: RegexMatchError => env.out.print("match error")
      end

      match \exhaustive\ r("There are 02 numbers in here.")
      | let matched: Match =>
        try
          env.out.print(matched(0)? + " was matched")
          env.out.print("The match started at " + matched.start_pos().string())
          env.out.print("The match ended at " + matched.end_pos().string())
        end
        matched.dispose()
      | RegexNoMatch => None
      | let _: RegexMatchError => env.out.print("match error")
      end
    end

    try
      let r = Regex("(\\d+)?\\.(\\d+)?")?
      match \exhaustive\ r("123.456")
      | let matched: Match =>
        try
          env.out.print(matched(0)? + " was matched")
          env.out.print("The first match was " + matched(1)?)
          env.out.print("The second match was " + matched(2)?)
        end
        matched.dispose()
      | RegexNoMatch => None
      | let _: RegexMatchError => env.out.print("match error")
      end
    end
