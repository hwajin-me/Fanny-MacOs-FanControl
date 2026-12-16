# Releasing

Releases are built, signed, and notarized on a Mac that has the Developer ID certificate. GitHub Actions then checks the published DMG and updates the Homebrew cask in `Casks/`. No repository secrets are needed.

```sh
scripts/release.sh 2.1.0 --dry-run   # build and notarize only
scripts/release.sh 2.1.0             # also commit, tag, push and publish
```

The shared FanControl scheme archives the app and embedded helper to `.build/products/FanControl.xcarchive`. The script signs the exported copy before notarization. Use the packaged DMG for distribution.

`Config/Version.xcconfig` sets MARKETING_VERSION and CURRENT_PROJECT_VERSION for both configurations. The release command overrides the version with its argument and increments the build number once. It records both values after validation and before pushing. A dry run leaves the file unchanged. The Homebrew cask tracks the published release separately.

The script uses the notary profile `open-caffeine-notary` from the keychain. Set `NOTARY_PROFILE` to use another one, or create one with `xcrun notarytool store-credentials NAME`.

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
