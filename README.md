<img src="app_icon.png" width="96" height="96" alt="">

# Fan Control for macOS

Monitor fan speeds and temperatures from the menu bar. Let macOS manage cooling, set a speed by hand, or switch between fan curves as your Mac moves between battery and external power.

**macOS 13 Ventura or later** · **Apple silicon and Intel** · [Download the latest DMG](https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases/latest/download/Fan.Control.dmg) · [Release notes](docs/FORK_CHANGELOG.md)

Fan control requires a Mac with a fan. Available sensors and controls vary by model.

## Install

Open the [signed and notarized disk image](https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases/latest/download/Fan.Control.dmg), drag **Fan Control** to **Applications**, and open it. You can also install it with Homebrew.

```sh
brew tap hwajin-me/fanny https://github.com/hwajin-me/Fanny-MacOs-FanControl
brew install --cask fanny-fan-control
```

You can monitor temperatures and fan speeds without administrator access. To change speeds, select **Authorize & Enable Fan Adjustments** on the dashboard and approve the macOS prompt. The app installs a privileged helper in `/Library/PrivilegedHelperTools`. Updates retain authorization unless the helper changes.

**To return control to macOS**, choose **Reset All to Auto** in the toolbar or menu bar. Closing the window leaves Fan Control running, and so do ⌘Q and **Quit** in the Dock: they close the window and the Dock icon, and the app stays in the menu bar. To quit, choose **Quit** in the menu bar menu. Logging out, restarting and shutting down still quit it. Quitting asks the helper to release the fans, including any you set manually. If that fails, the app offers to cancel quitting so you can retry. At moderate temperatures, macOS can then stop the fans for a while. To avoid that, turn on **Keep fan speeds when quitting** in Settings: manual and profile-controlled fans keep their speed until Fan Control starts again or macOS takes them back, for example after a restart. An update whose helper needs a new authorization still returns the fans to macOS first.

## What’s new in [2.3.9](https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases/tag/v2.3.9)

- ⌘Q and **Quit** in the Dock no longer stop fan control: they close the window and the Dock icon, and Fan Control keeps running in the menu bar. Only **Quit** in the menu bar menu, an update, logging out, restarting and shutting down quit the app.

### [2.3.8](https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases/tag/v2.3.8)

- **Keep fan speeds when quitting** lets fan commands that are under way finish first, so linked fans no longer end up half manual. After a failed command, or before an update whose helper needs a new authorization, the fans go back to macOS instead.
- Turning on a profile while the fans run faster than it asks now slows them down at the configured rate instead of at once.
- Switching profiles no longer returns the fans to macOS because a sensor of the previous profile stopped reporting.

### Keep fan speeds in [2.3.7](https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases/tag/v2.3.7)

- New in Settings: **Keep fan speeds when quitting**. On Apple Silicon, macOS stops the fans at moderate temperatures once it gets them back, for a minute or more. With this setting, quitting and updating leave the fans at their speed until Fan Control starts again, and it then continues with them.

### Menu bar style in [2.3.6](https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases/tag/v2.3.6)

- A new Tahoe fan style for the menu bar: swept blades turn inside a still ring, like the app icon. Choose it under **Menu Bar** › **Menu bar fan style**.

### Fan release in [2.3.5](https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases/tag/v2.3.5)

- Switching the last manual fan to Auto now hands control back to macOS completely. On Apple Silicon Macs that unlock fan control through Ftst, macOS could otherwise not take the fans back.
- If a fan command fails, the helper returns the other fans to macOS only when it can confirm that none of them is manual.
- After sleep, and whenever a fan changes from Auto to Manual again, Fan Control restores a manual fan that macOS took back.
- After updating, authorize fan adjustments once more because the helper changed.

### Fan handover in [2.3.4](https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases/tag/v2.3.4)

- Fans no longer stop when you take manual control while a profile runs. Fan Control used to return the fans to macOS first, which stopped them for about 12 seconds. It now hands them over directly.
- On Apple Silicon, macOS can take a fan back for several seconds after Fan Control takes over. Fan Control now sends the command again at the first automatic reading in that window.
- If a command fails for one fan, only that fan returns to macOS. The others keep their manual speeds.
- Right-click the fan curve to add a point where you clicked. A beep tells you when a point does not fit.
- A new app icon in the style of macOS Tahoe.
- Reliability: settings from iCloud without profiles are ignored, a sudden rise to 95 °C is accepted at once, signed sensor values decode correctly, and quitting releases the fans even when a helper command hangs.
- Efficiency: power state is read every 10 seconds instead of with every sensor reading, and the history chart reads only the selected time range.
- After updating, authorize fan adjustments once more because the helper changed.

### Crash fix in [2.3.3](https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases/tag/v2.3.3)

- Fixed a crash that could occur while reading temperatures when a GPU or battery sensor changed its value between two reads.
- The menu bar fan style setting now appears only in **Menu Bar** settings. The duplicate **Appearance** section has been removed from **Settings**.
- Fan Control now ignores out-of-range battery capacity and fan mode values instead of stopping.

### Linked fans in [2.3.2](https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases/tag/v2.3.2)

- **Sync All Fans Together** now matches percentages across fans with different RPM ranges. Linking existing manual targets uses the highest target percentage. Automatic fans stay automatic until you select Manual.
- After a successful mode command, allow two seconds for the hardware to report the change. A confirmed late reading clears the warning. Command failures still appear immediately.
- Inspect history without rebuilding the chart on every pointer movement. On macOS 15 and later, each series renders as a single plot.

### Fan panel in [2.3.1](https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases/tag/v2.3.1)

- Compare current RPM, mode and target speed in a single panel. Narrow windows stack the controls. The stationary ring shows actual speed relative to the fan’s maximum.
- In Manual mode, click the target RPM to choose Min, 20%, 50%, 80% or Max. The slider remains available for fine adjustments.
- Isolate RPM updates from the history chart and unchanged controls. In a synthetic test, 1,000 RPM changes produced zero parent dashboard notifications.

### Profiles and sync in [2.3.0](https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases/tag/v2.3.0)

- The dashboard adapts to fanless Macs and desktops. Temperature-only updates skip the fan panel.
- Choose profiles by exact Wi-Fi name, distance from a saved place, or both. [Set up automatic profiles](#hardware-and-automatic-profiles).
- [iCloud sync](#icloud-settings) now includes saved conditions, profile control, pinned profiles and app preferences. Update all Macs before editing shared settings.

### Power improvements in [2.2.5](https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases/tag/v2.2.5)

When Fan Control is only monitoring your Mac, it reads sensors less often on battery. The dashboard updates every two seconds on battery and every three seconds in Low Power Mode. With the window hidden, monitoring runs every six or ten seconds respectively.

Active fan curves and pending control changes still use a one-second polling interval. Confirmed mode and manual target changes bypass the display rate limit. The menu bar preview follows the same battery and Low Power Mode animation settings as the menu bar icon.

### Target display fix in 2.2.4

The dashboard now shows the target reported by each fan as soon as it enters Manual mode. During a slider drag, it previews the value you are choosing.

### Dashboard improvements in 2.2.3

- The dashboard uses a stationary SF Symbol, a circular gauge and live RPM. Menu bar animation remains optional.
- Auto and Manual show the requested choice immediately. **Changing fan mode…** stays visible until the helper finishes and the app reads the mode back. If confirmation fails, check the reported mode before retrying.
- Long history charts draw fewer points while preserving peaks and lows. Move the pointer across the chart to inspect the original samples.

### Menu bar improvements in 2.2.2

A simpler four-blade icon makes Fan Control easier to spot in the Dock. The menu bar reserves space for changing RPM and temperature readings. While a menu is open, the displayed readings and icon stay in place so you can move the pointer between items. Sensor sampling and fan control continue in the background. Close the menu to see the latest readings.

## Menus and shortcuts

- Open the **Fans** menu while the app is active, or click the menu bar icon from another app. Both menus let you switch profiles, choose a manual speed, and return all fans to automatic control.
- Click a temperature or fan reading in the menu bar dropdown to open the dashboard.
- Use **Check for Updates…** from the app menu or the menu bar icon. You can also enable daily checks in Settings.
- The dashboard and charts use more muted colors, with warmer colors highlighting heat.

| Shortcut | Opens | What you can do |
| --- | --- | --- |
| ⌘1 | Dashboard | See live RPM, available CPU, GPU and battery temperatures, and up to 24 hours of temperature and fan target history. |
| ⌘2 | Profiles & Rules | Create fan curves, set conditions, or pin a profile. |
| ⌘3 | Menu Bar | Choose an icon, animation, color, fans, speed format and temperature readings. |
| ⌘, | Settings | Configure iCloud sync, startup behavior and updates. |

![Dashboard with live fan speeds and temperature history](screenshot.png)

## Choose how to control the fans

| Goal | Steps |
| --- | --- |
| Let macOS decide | Choose **Reset All to Auto**. For a profile that hands control back to macOS, choose **Managed by macOS**. |
| Set a temporary speed | Open **Manual** in either menu and choose 20%, 40%, 50%, 80% or 100%. These presets apply to all fans and turn off profile control. Use the dashboard to adjust fans individually or link them. |
| Follow a temperature curve | In **Profiles & Rules**, add a fan curve, choose the sensor, and drag points or enter exact values in the table. Enable **Control fans with profiles**. |
| Switch automatically | Set conditions for power source, lid position, battery level, Low Power Mode, Wi-Fi network or location. Choose **Automatic** in the profile picker to remove a manual pin. |

Manual percentages describe the range between each fan’s minimum and maximum RPM. For example, 50% on a fan with a 2,000–6,000 RPM range targets 4,000 RPM.

### Curves and rules

A curve can use smooth or stepped transitions between up to eight points. Drag points to shape it. Double-click or right-click the graph to add a point, and press Delete or right-click a point to remove it. Below the first point, macOS controls the fans. For a single threshold, add a rule such as “When the CPU reaches 75 °C, request 80%.” Choose whether the highest speed or the first matching rule wins. Requests of 90% or more take priority and apply immediately.

If fans repeatedly speed up and slow down around a threshold, adjust the cooling confirmation time or the fall rate. The history chart lets you compare the requested speed against temperatures.

<details>
<summary>Fan curve editor</summary>

![Fan curve editor with graph and table](screenshot1.png)

</details>

### Menu bar and sync

Display speeds as RPM, compact numbers, or percentages. Choose a fan, the Tahoe fan with swept blades in a ring, a ring, dot, or ringed dot, or show just the readings. Animation pauses on battery by default.

<details>
<summary>Menu bar options</summary>

![Menu bar appearance and reading options](screenshot2.png)

</details>

### Linked speed adjustments

**Sync All Fans Together** uses the same percentage of each fan’s adjustable range. For example, 50% is halfway between that fan’s minimum and maximum RPM. Turning on sync while all fans are under manual control aligns them to the highest existing target percentage. Automatic fans remain automatic until you choose Manual. Loading the preference from iCloud does not issue a speed command.

### Hardware and automatic profiles

The dashboard follows hardware readings. A Mac mini or Mac Studio shows the available fans and sensors without a battery placeholder. On a fanless Mac, available temperatures and their history remain visible without fan controls. Unreadable fan data is reported separately.

Under **Profiles & Rules**, edit a non-default profile. Enter the exact Wi-Fi name or use **Check Wi-Fi**, then choose the detected network. To set a radius of 100 m to 5 km, choose **Find my location → Save this place**. Allow Location Services on each Mac. In **Automatic**, all conditions on a profile must match. An unavailable network or missing, stale or imprecise location cannot satisfy its condition. Pinning a profile overrides conditions.

### iCloud settings

Enable **Settings → Sync settings with iCloud** on each Mac. The readable JSON document at `iCloud Drive/Fan Control/Settings.json` includes **saved SSIDs, place coordinates and radii**, profiles, rules, control enablement, pinned profile, response, linked fans, menu bar, chart, login, Dock and update preferences. Enabling profile control or pinning a profile can affect other authorized Macs. Live readings, current location, sensor history and macOS permissions stay local. When a shared login preference differs, choose **Apply on this Mac** in Settings to change local registration. macOS may require approval.

Update all Macs before editing shared settings. The app reads older documents and writes version 2 so older versions cannot silently ignore Wi-Fi or location conditions.

## Uninstall

Choose **Reset All to Auto**, then quit Fan Control. If you installed it with Homebrew, the following command also removes the helper, local preferences and saved window state.

```sh
brew uninstall --cask --zap fanny-fan-control
```

For a manual installation, move **Fan Control.app** to the Trash. To remove its installed helper versions, run the following command.

```sh
sudo rm -f /Library/PrivilegedHelperTools/com.pair.FanControl.smc-helper.*
```

The shared settings file in iCloud Drive is separate from the local installation.

## Build and test

Open `FanControl.xcodeproj` in Xcode 26 or later. Select **FanControl** and **My Mac**. Use ⌘R to run, ⌘U to test, or Product → Archive for a Release build. The app embeds `smc-helper` automatically. The separate `thermal-load` scheme builds the optional load generator.

Edit `Config/Version.xcconfig` for the app version and build number. For target or file membership changes, edit `project.yml`, run `xcodegen generate`, and commit the generated project and plist together. Normal builds use the checked-in project directly.

The command line and CI use the same project. With full Xcode selected, run

```sh
scripts/test.sh
./build.sh
open "Fan Control.app"
```

In the Xcode Test navigator, run `FanControlTests → FanSpeedTests` to check slider commands and mode feedback separately. These tests record requested RPMs with synthetic fan readings. They never start the helper or change hardware settings.

The tests cover rules and profiles, sync, updates, sensor and fan status, power-aware polling, and menu layout. After the checks, run `.build/Xcode/Build/Products/Debug/menu-tests --benchmark` to compare cold and cached label formatting with synthetic readings.

The build produces a universal app and helper targeting macOS 13, plus a DMG or a fallback ZIP. It uses a Developer ID certificate when available and otherwise signs ad hoc. For a local Apple silicon build with ad hoc signing, run `ARCHS=arm64 SIGNING_IDENTITY=- ./build.sh`.

| Directory | Contents |
| --- | --- |
| `App/`, `Views/` | App lifecycle, menus, SwiftUI screens, iCloud sync and updates |
| `Models/`, `ViewModels/` | Profiles, curves, history and live control state |
| `Core/`, `Helper/` | SMC access, sensors, thermal response and the privileged fan helper |
| `Localization/`, `tools/` | Translations and test programs |

The app supports English, French, German, Korean, Simplified Chinese and Spanish. See the [localization guide](docs/LOCALIZATION.md), [release guide](docs/RELEASING.md) and [fork change record](docs/FORK_CHANGELOG.md).

[MIT License](LICENSE)
