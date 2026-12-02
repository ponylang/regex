// in your code this `use` statement would be:
// use "regex"
use "../../regex"

actor Main
  new create(env: Env) =>
    // Split a string and match the `iso^` union inline.
    try
      let comma = Regex(",\\s*")?
      match \exhaustive\ comma.split("alpha, beta, gamma")
      | let parts: Array[String] val =>
        let joined: String = " | ".join(parts.values())
        env.out.print("split: " + joined)
      | RegexInvalidOffset => env.out.print("split: invalid offset")
      | RegexInvalidUtf8 => env.out.print("split: invalid UTF-8")
      | RegexLimitExceeded => env.out.print("split: limit exceeded")
      | RegexDisposed => env.out.print("split: regex disposed")
      | RegexEngineError => env.out.print("split: engine error")
      end
      comma.dispose()
    end

    // Replace matches and distinguish `RegexNoMatch` from
    // `RegexInvalidReplacement` and `RegexMatchError`.
    try
      let word = Regex("(?<w>[a-z]+)")?
      match \exhaustive\ word.replace("hi yo", "[${w}]" where global = true)
      | let out: String => env.out.print("replaced: " + out)
      | RegexNoMatch => env.out.print("replace: no match")
      | RegexInvalidReplacement => env.out.print("replace: invalid template")
      | let _: RegexMatchError => env.out.print("replace: match error")
      end

      match \exhaustive\ word.replace("hi", "${bad")
      | let out: String => env.out.print("replaced: " + out)
      | RegexNoMatch => env.out.print("replace: no match")
      | RegexInvalidReplacement =>
        env.out.print("bad template reported RegexInvalidReplacement")
      | let _: RegexMatchError => env.out.print("replace: match error")
      end
      word.dispose()
    end

    // Look up named capture indices and handle missing or duplicate names.
    try
      let r = Regex("(?J)(?<dup>a)(?<ok>b)|(?<dup>c)")?
      for name in ["ok"; "missing"; "dup"].values() do
        match \exhaustive\ r.index(name)
        | let idx: USize => env.out.print(name + " -> index " + idx.string())
        | RegexCaptureNotFound => env.out.print(name + " -> not found")
        | RegexDuplicateCaptureName =>
          env.out.print(name + " -> duplicate capture name")
        | RegexDisposed => env.out.print(name + " -> regex disposed")
        end
      end
      r.dispose()
    end

    // Distinguish concrete match failures from a normal non-match.
    try
      let limited = Regex("(*LIMIT_MATCH=100)(?:a+)+b")?
      let subject: String = ("a" * 20) + "cb"
      match \exhaustive\ limited.has_match(subject)
      | true => env.out.print("matched")
      | false => env.out.print("no match")
      | RegexLimitExceeded =>
        env.out.print("backtracking reported RegexLimitExceeded")
      | RegexInvalidOffset => env.out.print("invalid offset")
      | RegexInvalidUtf8 => env.out.print("invalid UTF-8")
      | RegexDisposed => env.out.print("regex disposed")
      | RegexEngineError => env.out.print("engine error")
      end

      match \exhaustive\ limited.has_match("ab", 5)
      | true => env.out.print("matched")
      | false => env.out.print("no match")
      | RegexInvalidOffset =>
        env.out.print("out-of-range offset reported RegexInvalidOffset")
      | let _: RegexMatchError => env.out.print("other match error")
      end

      limited.dispose()
      match \exhaustive\ limited.has_match("ab")
      | true => env.out.print("matched")
      | false => env.out.print("no match")
      | RegexDisposed =>
        env.out.print("disposed regex reported RegexDisposed")
      | let _: RegexMatchError => env.out.print("other match error")
      end
    end
