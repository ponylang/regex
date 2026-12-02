## Fix `Match.find` truncating capture names at NUL bytes

Previously, when a capture name contained a NUL byte (`\0`), `Match.find` truncated the name at the first NUL byte and looked up that prefix instead of raising an error. For example, for a match `m` of `(?<foo>abc)` on `"abc"`, `m.find("foo\0bar")?` and `m.find("foo\0")?` returned `"abc"`. `Match.find` now raises an error whenever the capture name contains a NUL byte.
