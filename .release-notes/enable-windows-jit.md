## Enable PCRE2 JIT support in Windows builds

`Regex` now uses JIT matching on Windows when `jit` is `true`.

Previously, `.\make.ps1 libs`, `corral fetch`, and `corral update` built PCRE2 on Windows without JIT support. `Regex` always ran without JIT even when `jit` was `true`.

When you upgrade an existing Windows checkout or dependent project, running `.\make.ps1 libs`, `corral fetch`, or `corral update` automatically rebuilds PCRE2 with JIT support.
