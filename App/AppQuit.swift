import AppKit

/// Only Quit in the menu bar menu, an update and macOS powering off quit the app.
/// Any other quit (⌘Q, the Dock, AppleScript) only hides the window and the Dock
/// icon: the app keeps running in the menu bar so the fans stay under control.
@MainActor
enum AppQuit {
    static var quitsForReal = false

    /// Quits the app, instead of only closing its window and Dock icon.
    static func quit() {
        quitsForReal = true
        NSApp.terminate(nil)
    }
}
