# spm-licenses

`spm-licenses` turns the dependencies in a SwiftPM `Package.resolved` file into
an Apple Settings bundle acknowledgments pane.

It supports `Package.resolved` schema versions 1, 2, and 3, and fetches one
root-level license, copyright, or notice file from each public GitHub dependency
at its immutable pinned revision.

## Requirements

- macOS 15 Sequoia or newer
- Public GitHub dependencies using HTTPS or SSH-style repository locations

Private repositories and hosts other than GitHub are intentionally unsupported.

## Installation

With Homebrew, after the first signed release:

```sh
brew install dniklewicz/tap/spm-licenses
```

Or download the archive for your Mac from
[GitHub Releases](https://github.com/dniklewicz/spm-licenses/releases), verify
the published SHA-256 checksum, and place `spm-licenses` somewhere on `PATH`.
Prerelease binaries are explicitly unsigned and unnotarized, so macOS
Gatekeeper may prevent them from running.

You can also build from source:

```sh
swift build -c release
cp .build/release/spm-licenses /usr/local/bin/
```

## Usage

```text
spm-licenses --input <Package.resolved> [--output <directory>] [--strict]
spm-licenses --version
```

`--output` defaults to the current directory. By default, individual packages
that cannot be processed are reported as warnings and skipped. `--strict`
makes any skipped package fail the command without changing existing output.
Unreadable or malformed input and unknown future lockfile schemas are always
fatal.

Example:

```sh
spm-licenses \
  --input MyApp.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved \
  --output MyApp/Settings.bundle
```

The command replaces only these managed paths:

```text
Settings.bundle/
├── Acknowledgments.plist
└── acknowledgments/
    ├── 0001-example-package.plist
    └── …
```

Reference `Acknowledgments` from `Settings.bundle/Root.plist` with a child pane:

```xml
<dict>
  <key>Type</key>
  <string>PSChildPaneSpecifier</string>
  <key>Title</key>
  <string>Acknowledgments</string>
  <key>File</key>
  <string>Acknowledgments</string>
</dict>
```

Generated package panes store license text in
`PSGroupSpecifier.FooterText`. Package order and filenames are deterministic.
Existing unrelated Settings bundle files are left alone.

## License selection and limitations

For each package, the command picks the first root file by the following
case-insensitive priority, sorting lexicographically inside a priority:

1. `LICENSE`, `LICENCE`, or `COPYING`
2. The same exact names with `.txt`
3. The same exact names with `.md`
4. Prefixed variants such as `LICENSE-APACHE`
5. `COPYRIGHT*`
6. `NOTICE*`

This is deliberately a first-file, best-effort generator. It does not interpret
license terms, follow references to additional files, establish attribution
requirements, or determine whether generated notices are legally sufficient.
Review the generated output and every dependency's terms before distribution.

## Development

See [CONTRIBUTING.md](CONTRIBUTING.md). Security reports should follow
[SECURITY.md](SECURITY.md).

## License

`spm-licenses` is available under the [MIT License](LICENSE). Dependency notices
for the tool itself are listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
