use @pony_os_stderr[Pointer[U8]]()
use @fprintf[I32](stream: Pointer[U8] tag, fmt: Pointer[U8] tag, ...)
use @exit[None](status: I32)

primitive _Unreachable
  """
  Panic for a code path that the compiler requires but the code cannot reach.
  Prints the location to stderr, then exits.
  """

  fun apply(loc: SourceLoc = __loc) =>
    @fprintf(
      @pony_os_stderr(),
      ("Unreachable code reached at %s:%s in %s.%s\n" +
        "Please file an issue at " +
        "https://github.com/ponylang/regex/issues\n").cstring(),
      loc.file().cstring(),
      loc.line().string().cstring(),
      loc.type_name().cstring(),
      loc.method_name().cstring())
    @exit(1)
