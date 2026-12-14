# macOS Fan Control Utility

A sleek, native SwiftUI macOS application designed for real-time monitoring and manual/automated control of MacBook fan speeds. Compatible with both Intel and Apple Silicon (M1/M2/M3/M4/M5+) architectures.

![Main dashboard](screenshot.png)

![Fan curve editor](screenshot1.png)

![Menu bar options](screenshot2.png)


It has two parts: a SwiftUI app that reads the System Management Controller (SMC), and a privileged command-line helper (`smc-helper`) that changes fan speeds.

---

## Features

- **Dashboard**: Live fan speeds with an animated fan and speed gauge, temperatures, and a 24-hour history graph.
- **Fan curves**: Set the speed for the whole temperature range at once. Drag points on a graph or type exact values in a table, with smooth or stepped transitions and four presets.
- **Threshold rules**: Simple rules such as _if CPU ≥ 75 °C, run all fans at 80%_. Rules can be reordered. Either the highest speed or the first matching rule wins.
- **Profiles**: Use different rules on battery or power adapter, with the lid open or closed, at a low charge level, or in Low Power Mode. A profile can also keep a constant speed, leave the fans to macOS, or be pinned by hand.
- **Menu bar item**: Show a fan (round, angular, or Apple style), a ring gauge, a dot, or a dot in a circle, with optional animation and your choice of color. Show the speed as `2400 RPM`, `2400`, `2.4k`, or a percentage, for one fan or all of them, next to temperatures.
- **Stable response**: Adjustable rise and fall rates, cooling hysteresis, deadband, and cooling confirmation reduce audible hunting. Requests of 90% or more are applied at once.
- **Manual control**: A slider and presets for each fan, optionally linked. Manual changes turn profile control off.
- **Low energy use**: Sensors are read inside the app, hidden windows are not redrawn, and menu bar animation rests on battery by default.
- **Updates**: Fan Control checks GitHub once a day and installs signed updates on request.
- **Languages**: English, French, German, Spanish, Simplified Chinese, and Korean. English and French have been partly verified; see [docs/LOCALIZATION.md](docs/LOCALIZATION.md).

The interface uses Liquid Glass on macOS 26 and later and system materials on earlier versions.

---

## Install

```sh
brew tap hwajin-me/fanny https://github.com/hwajin-me/Fanny-MacOs-FanControl
brew install --cask fanny-fan-control
```

Or download the DMG from [Releases](https://github.com/hwajin-me/Fanny-MacOs-FanControl/releases).

---

## Project structure

- **`Core/`**: SMC access, sensor reading, power conditions, the thermal controller, the helper client, and update logic.
- **`Models/`**: Rules, fan curves, profiles, and temperature history.
- **`ViewModels/`**: `FanViewModel` connects sensors, profiles, and the helper to the interface.
- **`Views/`**: The pages of the window, the curve editor, and the shared design helpers.
- **`App/`**: App entry point, menu bar item, and updater.
- **`Helper/`**: The setuid command-line tool that changes fan speeds.
- **`tools/`**: Checks for rules, synchronization and updates.

Run the checks with `scripts/test.sh`. Releases are described in [docs/RELEASING.md](docs/RELEASING.md).

---

## Prerequisites

- **Operating System**: macOS 13.0 Ventura or newer.
- **Build Tools**: Swift compiler (installed via Xcode or Xcode Command Line Tools).

---

## 🛠️ Build and Compilation

Clone the repository and run the automated packager script inside the project directory:

```bash
# Make the build script executable
chmod +x build.sh

# Compile and package the application bundle
./build.sh
```

This compiles `smc-helper` and `FanControl`, drafts the app metadata (`Info.plist`), and processes the visual assets to output a standard application bundle: **`Fan Control.app`**. It normally also creates **`Fan Control.dmg`**. If the local macOS environment cannot create a disk image, it creates **`Fan Control.zip`** instead; unzip it and move the app to Applications.

By default, the build script pins the app and helper binaries to macOS 13.0 and creates a Universal 2 bundle for both Intel and Apple Silicon Macs. You can override those defaults when needed:

```bash
MACOS_DEPLOYMENT_TARGET=14.0 ARCHS="arm64" ./build.sh
```

The script signs with your Developer ID certificate if you have one and otherwise with an ad hoc signature. To force an ad hoc signature:

```bash
ARCHS="arm64" SIGNING_IDENTITY="-" ./build.sh
```

---

## 🚀 How to Run the App

1. **Launch the Application**:
   Open the application bundle in Finder or launch it from your terminal:

   ```bash
   open "Fan Control.app"
   ```

2. **Configure Privilege Setup (Required Once)**:
   Writing custom values to the SMC requires administrative permission. On the first launch, follow these steps to configure access:
   - Click the orange **"Authorize & Enable Fan Adjustments"** button in the app window.
   - Enter your macOS administrator password when prompted.

   The app then copies the helper to `/Library/PrivilegedHelperTools`, because macOS does not allow changes inside an installed app. Updates keep this authorization unless the helper itself changes. `brew uninstall --zap fanny-fan-control` removes it, or run:

   ```bash
   sudo rm -f /Library/PrivilegedHelperTools/com.pair.FanControl.smc-helper.*
   ```

---

## 🔒 Safety & System Restoration

To return your fans to macOS automatic controller management:

- Select **Auto** in the mode picker for individual fans.
- Click the **"Reset All to Auto"** button in the toolbar.
- Quit the app. This also releases fans that were set by hand. Closing only the window keeps the app running in the menu bar.

---

## 📄 License

This project is open-source software licensed under the [MIT License](LICENSE).

## Fork and upstream handoff notes

For the full change record, safety notes, local validation, and the proposed
upstream pull-request split for this fork, see [docs/FORK_CHANGELOG.md](docs/FORK_CHANGELOG.md).

Translation coverage and the standard macOS localization workflow are described
in [docs/LOCALIZATION.md](docs/LOCALIZATION.md).
