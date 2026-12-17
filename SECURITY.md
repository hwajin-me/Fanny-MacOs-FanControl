# Fanner security and privacy

## Report a problem

Send a private report to the project maintainer. Include the app version and build, macOS version, Mac model, reproduction steps and observed behavior. Avoid public issues for sensitive details.

Remove account identifiers, signing information, network names and coordinates from logs and screenshots. Do not attach the entire iCloud settings file. Optional sync stores readable settings in `iCloud Drive/Fan Control/Settings.json`.

## Helper cleanup

Local builds can install a privileged helper for fan writes. Choose **Reset All to Auto** and quit Fanner from the menu bar before cleanup. If reset fails, resolve it before removing the helper.

To inspect installed Fanner helper versions, run

```sh
find /Library/PrivilegedHelperTools -maxdepth 1 -type f -name 'us.myong.Fanner.smc-helper.[0-9]*' -print
```

An administrator can remove the exact Fanner files identified above after verifying ownership and the versioned filename. Leave other apps’ helpers in place. Removing the helper disables fan writes until authorization succeeds again.
