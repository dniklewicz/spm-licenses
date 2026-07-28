# Contributing

Issues and pull requests are welcome.

## Local checks

Use Swift 6 on macOS 15 or newer:

```sh
swift format lint --recursive --strict Sources Tests Package.swift
swift test
swift build -c release
git diff --check
```

Tests use Swift Testing. Network and filesystem behavior must stay injectable;
tests must not depend on live GitHub responses. Add a changelog entry for
user-visible behavior.

By contributing, you agree that your contribution is licensed under the MIT
License in this repository.

Maintainers should also follow [RELEASING.md](RELEASING.md).
