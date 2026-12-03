# Changelog

All notable changes to this project are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.0-beta.2] - 2026-07-28

### Fixed

- Execute the asynchronous generation command instead of showing help for valid
  invocations.
- Exercise the packaged command entry point in CI and release builds.

## [0.1.0-beta.1] - 2026-07-28

### Added

- SwiftPM-native `spm-licenses` command for macOS 15 and newer.
- Parsing for `Package.resolved` schemas 1, 2, and 3.
- Deterministic Settings bundle acknowledgment generation for public GitHub
  dependencies.
- Best-effort and strict generation modes.
- Transactional replacement of managed output.

[Unreleased]: https://github.com/dniklewicz/spm-licenses/compare/v0.1.0-beta.2...HEAD
[0.1.0-beta.2]: https://github.com/dniklewicz/spm-licenses/compare/v0.1.0-beta.1...v0.1.0-beta.2
[0.1.0-beta.1]: https://github.com/dniklewicz/spm-licenses/releases/tag/v0.1.0-beta.1
