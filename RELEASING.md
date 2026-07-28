# Releasing

Releases are intentionally gated on working Developer ID and App Store Connect
notarization credentials. Do not create a version tag until CI passes on `main`
and all repository secrets below are configured.

## Repository secrets

- `DEVELOPER_ID_APPLICATION_CERT_BASE64`
- `DEVELOPER_ID_APPLICATION_CERT_PASSWORD`
- `DEVELOPER_ID_APPLICATION_IDENTITY`
- `RELEASE_KEYCHAIN_PASSWORD`
- `APP_STORE_CONNECT_KEY_BASE64`
- `APP_STORE_CONNECT_KEY_ID`
- `APP_STORE_CONNECT_ISSUER_ID`
- `HOMEBREW_TAP_TOKEN`

`HOMEBREW_TAP_TOKEN` should be a fine-grained token with only the access needed
to create and merge pull requests in `dniklewicz/homebrew-tap`.

## Repository settings

Before the first release:

1. Enable issues and private vulnerability reporting.
2. Enable secret scanning and push protection.
3. Set default Actions permissions to read-only.
4. Protect `main` with a ruleset that requires both CI architecture jobs.
5. Create the public `dniklewicz/homebrew-tap` repository and allow auto-merge.

## Release process

1. Update `CHANGELOG.md` and the command version.
2. Run the checks from `CONTRIBUTING.md`.
3. Create and push an annotated `vX.Y.Z` tag.
4. Let the release workflow build, sign, notarize, and verify both native
   archives.
5. Confirm the GitHub release contains both archives, their SHA-256 files, and
   `THIRD_PARTY_NOTICES.md`.
6. Confirm the tested Homebrew tap pull request auto-merges.

Never manually publish an unsigned archive under an official version tag.
