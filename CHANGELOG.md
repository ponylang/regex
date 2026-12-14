# Change Log

All notable changes to this library will be documented in this file. This project adheres to [Semantic Versioning](http://semver.org/) and [Keep a CHANGELOG](http://keepachangelog.com/).

## [unreleased] - unreleased

### Fixed


### Added


### Changed

- Update to work with ponyc 0.79.0 ([PR #145](https://github.com/ponylang/regex/pull/145))

## [3.0.0] - 2026-12-03

### Fixed

- Fix `matches` on empty matches, and match positions for patterns that use `\K` ([PR #100](https://github.com/ponylang/regex/pull/100))
- Fix `Regex.index` failing to link ([PR #117](https://github.com/ponylang/regex/pull/117))
- Fix `Regex.split` holding match data until garbage collection ([PR #118](https://github.com/ponylang/regex/pull/118))
- Fix `(*NO_JIT)` matching, JIT UTF-8 and offset checks, and slow `matches` and `split` ([PR #120](https://github.com/ponylang/regex/pull/120))
- Fix JIT stack limit failures on backtracking patterns ([PR #121](https://github.com/ponylang/regex/pull/121))
- Enable PCRE2 JIT support in Windows builds ([PR #122](https://github.com/ponylang/regex/pull/122))
- Make global `Regex.replace` consistent across PCRE2 versions ([PR #124](https://github.com/ponylang/regex/pull/124))
- Fix `Match` memory safety after disposal and garbage collection ([PR #123](https://github.com/ponylang/regex/pull/123))
- Fix `Match.find` truncating capture names at NUL bytes ([PR #132](https://github.com/ponylang/regex/pull/132))
- Fix `Match.apply` and `Match.find` returning empty arrays for `Array[U8] iso` ([PR #133](https://github.com/ponylang/regex/pull/133))

### Added

- Add `Match.end_pos_exclusive()` ([PR #108](https://github.com/ponylang/regex/pull/108))
- Add compile options to `Regex.create` ([PR #110](https://github.com/ponylang/regex/pull/110))
- Add `RegexEscape.pattern` to escape literal text for patterns ([PR #126](https://github.com/ponylang/regex/pull/126))

### Changed

- Reject `\C` in regular expression patterns ([PR #119](https://github.com/ponylang/regex/pull/119))

## [2.0.0] - 2026-10-14

### Changed

- Update for ponyc 0.76.0 ([PR #97](https://github.com/ponylang/regex/pull/97))

## [1.1.7] - 2026-05-30

### Changed

- Update PCRE2 to 10.47 on Windows ([PR #83](https://github.com/ponylang/regex/pull/83))

## [1.1.6] - 2024-12-05

### Changed

- Use the native `Expand-Archive` command on Windows instead of 7-Zip ([PR #60](https://github.com/ponylang/regex/pull/60))

## [1.1.5] - 2022-02-26

### Fixed

- Update to address PonyTest package being renamed ([PR #40](https://github.com/ponylang/regex/pull/40))
- Remove hardcoded Visual Studio version ([PR #41](https://github.com/ponylang/regex/pull/41))

## [1.1.4] - 2022-02-10

### Added

- Support for using ponyup on Windows ([PR #39](https://github.com/ponylang/regex/pull/39))

## [1.1.3] - 2022-02-02

### Fixed

- Update prce2 download location ([PR #37](https://github.com/ponylang/regex/pull/37))

## [1.1.2] - 2021-03-26

### Changed

- Declare all FFI functions ([PR #29](https://github.com/ponylang/regex/pull/29))

## [1.1.1] - 2021-02-08

## [1.1.0] - 2020-08-22

### Added

- Build Windows libs upon fetch. ([PR #24](https://github.com/ponylang/regex/pull/24))

## [1.0.1] - 2020-08-11

### Added

- Make installation easier on Windows ([PR #22](https://github.com/ponylang/regex/pull/22))

## [1.0.0] - 2019-09-01

### Added

- Initial release

