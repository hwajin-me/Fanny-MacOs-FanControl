# Releasing

Releases are built by GitHub Actions. Pushing a tag such as `v2.1.0` runs the checks, builds a universal app, signs it with the Developer ID certificate, has Apple notarize it, publishes the DMG on GitHub, and updates the Homebrew cask in `Casks/`.

## Set up once

1. In Keychain Access, export your **Developer ID Application** certificate together with its private key as a `.p12` file with a password.
2. In App Store Connect, open **Users and Access → Integrations → App Store Connect API** and create a team key with the **Developer** role. Download the `.p8` file and note the key ID and the issuer ID.
3. Run `scripts/setup-release-secrets.sh DeveloperID.p12 AuthKey_KEYID.p8`. It checks the notary key and stores five repository secrets: `DEVELOPER_ID_P12_BASE64`, `DEVELOPER_ID_P12_PASSWORD`, `NOTARY_KEY_BASE64`, `NOTARY_KEY_ID`, and `NOTARY_ISSUER_ID`.
4. Delete the exported `.p12` file.

## Publish a version

```sh
scripts/release.sh 2.1.0
```

The script needs a clean `main` branch. It records the version in `build.sh`, commits, tags, and pushes. The workflow does the rest.

## How users get updates

- **In the app:** Fan Control asks GitHub once a day for the latest release. It installs an update only after a click, and only if the update is signed by the same team as the installed app. After an update, the helper has to be authorized again.
- **Homebrew:**

  ```sh
  brew tap hwajin-me/fanny https://github.com/hwajin-me/Fanny-MacOs-FanControl
  brew install --cask fanny-fan-control
  ```

Version 2.0 and earlier have no update check and are signed by another team, so their users have to install this version by hand once.

## Build on your Mac

`./build.sh` uses your Developer ID certificate if there is one and an ad hoc signature otherwise. To notarize a local build, save a profile with `xcrun notarytool store-credentials NAME` and run `NOTARY_PROFILE=NAME ./build.sh`.
