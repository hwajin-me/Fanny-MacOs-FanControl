# Fanner releases

Distribute the full macOS app through GitHub Releases and Homebrew only. Do not upload Fanner to TestFlight.

1. Run `scripts/test.sh` and verify the version in `Config/Version.xcconfig`.
2. Use `./build.sh` for local packaging. For distribution, configure Developer ID signing and a notarytool keychain profile. Run `scripts/release.sh VERSION --dry-run` to verify the notarized app and DMG without publishing.
3. From a clean main branch, `scripts/release.sh VERSION` increments the build, commits the version, pushes main and the tag, and publishes Fanner.dmg. The release workflow updates the Homebrew cask.
4. Check the cask SHA-256 against the published DMG and verify installation using the [Homebrew instructions](../README.md#install-and-update).

## Test on a Mac

Check the menu bar, sensor readings, helper authorization, manual control and return to automatic mode. Verify updates, location and iCloud sync separately. Keep personal data out of [reports](../SECURITY.md).
