primitive _Copy
  fun extra(): USize => 0

primitive _EscapeByte
  fun extra(): USize => 1

primitive _EscapeNul
  fun extra(): USize => 3

type _EscapeAction is (_Copy | _EscapeByte | _EscapeNul)

primitive RegexEscape
  """
  Escape literal text for use inside a `Regex` pattern.
  """

  fun pattern(text: ByteSeq box): String =>
    """
    Return a PCRE2 pattern fragment that matches `text` literally.

    The returned fragment matches `text` literally in normal mode, `(?x)`,
    `(?xx)`, `(*UCP)`, and with any `RegexCompileOption` (subject to active
    options such as case-insensitive matching under `RegexCaseless`), as long
    as the compiled pattern fits within PCRE2's size limit. Bound untrusted
    input length before escaping and compiling.

    The exact escape spelling is not part of the contract and may change
    between releases. The returned string never contains raw NUL bytes.

    Valid UTF-8 input produces valid UTF-8 output. Invalid UTF-8 input produces
    invalid UTF-8 output, and concatenating two escaped fragments never makes
    invalid UTF-8 valid, so `Regex.create` rejects the result.

    The result has no surrounding group. To apply a quantifier to the whole
    literal, wrap it in `(?:...)`. For empty input, `pattern` returns `""`;
    guard against empty input before quantifiers (including `{m,n}`),
    alternations, and `Regex.split` or `Regex.replace`.

    Use the result only in normal or grouped pattern expression context. Do not
    use it:

    - as the replacement argument to `Regex.replace` (`Regex.replace` expands
      `$` references and treats `\` literally),
    - inside `[...]` or `(?[...])` character classes,
    - inside `\Q...\E` quote blocks,
    - inside `(?#...)` or `(?x)` `#` comments,
    - inside `(*VERB:...)` arguments,
    - immediately after an unescaped `\` or an unbraced numeric, octal, or
      short hex escape (`\1`, `\0`, `\xA`; use `\g{1}`, `\o{...}`, `\x{...}`,
      or `(?:...)` instead).
    """
    let n = text.size()
    if n == 0 then
      return ""
    end

    // Pony String reserves 1 byte for its trailing NUL, so max length is
    // USize.max_value() - 1.
    if n == USize.max_value() then
      _capacity_overflow()
      return ""
    end

    var out_size: USize = n
    var cont: U8 = 0
    var i: USize = 0
    while i < n do
      let b = try text(i)? else _Unreachable(); 0 end
      (let action, cont) = _step(b, cont)
      let extra = action.extra()
      if extra > 0 then
        (out_size, let overflow) = out_size.addc(extra)
        if overflow or (out_size == USize.max_value()) then
          _capacity_overflow()
          return ""
        end
      end
      i = i + 1
    end

    let out = recover String(out_size) end
    cont = 0
    i = 0
    while i < n do
      let b = try text(i)? else _Unreachable(); 0 end
      (let action, cont) = _step(b, cont)
      match \exhaustive\ action
      | _Copy =>
        out.push(b)
      | _EscapeByte =>
        out.push('\\')
        out.push(b)
      | _EscapeNul =>
        out.append("\\x00")
      end
      i = i + 1
    end
    consume out

  fun _step(b: U8, cont: U8): (_EscapeAction, U8) =>
    """
    Choose the escape action for byte `b` given remaining expected UTF-8
    continuation bytes `cont`.
    """
    if b == 0 then
      (_EscapeNul, 0)
    elseif b < 0x80 then
      let is_alnum =
        ((b >= '0') and (b <= '9')) or
        ((b >= 'A') and (b <= 'Z')) or
        ((b >= 'a') and (b <= 'z'))
      (if is_alnum then _Copy else _EscapeByte end, 0)
    elseif (b and 0xC0) == 0x80 then
      if cont > 0 then
        (_Copy, cont - 1)
      else
        (_EscapeByte, 0)
      end
    elseif (b >= 0xC2) and (b <= 0xDF) then
      (_EscapeByte, 1)
    elseif (b >= 0xE0) and (b <= 0xEF) then
      (_EscapeByte, 2)
    elseif (b >= 0xF0) and (b <= 0xF4) then
      (_EscapeByte, 3)
    else
      // Invalid UTF-8 bytes: 0xC0, 0xC1, and 0xF5..0xFF.
      (_EscapeByte, 0)
    end

  fun _capacity_overflow() =>
    @fprintf(
      @pony_os_stderr(),
      ("RegexEscape.pattern: escaped output exceeds maximum String " +
        "capacity\n").cstring())
    @exit(1)
