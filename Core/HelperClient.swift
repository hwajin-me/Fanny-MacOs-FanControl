import CryptoKit
import Darwin
import Foundation

/// Serializes helper writes so an older command cannot finish after a newer reset.
final class HelperClient {
    /// The helper inside the app. macOS protects installed apps from changes, even by
    /// root, so it cannot get its privileges there and is copied to `path`.
    static var bundledPath: String {
        let bundled = Bundle.main.bundlePath + "/Contents/MacOS/smc-helper"
        return FileManager.default.fileExists(atPath: bundled)
            ? bundled : FileManager.default.currentDirectoryPath + "/smc-helper"
    }

    /// Raise the number at the end when `Helper` or `Core/SMC.swift` changes how fans are
    /// controlled. The app then asks for authorization again; other updates keep it.
    static let path = "\(directory)/\(name).1"
    private static let directory = "/Library/PrivilegedHelperTools"
    private static let name = "com.pair.FanControl.smc-helper"

    /// Shell command, to be run as root, that installs the bundled helper. Root checks its
    /// own copy before giving it privileges, since the user can change the original.
    static func installCommand() throws -> String {
        let source = try Data(contentsOf: URL(fileURLWithPath: bundledPath))
        let digest = SHA256.hash(data: source).map { String(format: "%02x", $0) }.joined()
        let quoted = "'" + bundledPath.replacingOccurrences(of: "'", with: "'\\''") + "'"
        return [
            "set -e; umask 077",
            "/bin/mkdir -p -m 755 \(directory)",
            "new=$(/usr/bin/mktemp \(directory)/\(name).XXXXXX)",
            "trap '/bin/rm -f \"$new\"' EXIT",
            "/bin/cat \(quoted) > \"$new\"",
            "test \"$(/usr/bin/shasum -a 256 < \"$new\" | /usr/bin/cut -c1-64)\" = \(digest)",
            "/usr/sbin/chown root:wheel \"$new\"",
            "/bin/chmod 4755 \"$new\"",
            "/bin/mv -f \"$new\" \(path)"
        ].joined(separator: "; ")
    }

    static var isAuthorized: Bool {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: path),
              let permissions = attributes[.posixPermissions] as? NSNumber,
              let owner = attributes[.ownerAccountID] as? NSNumber else { return false }
        return permissions.intValue & 0o4000 != 0 && owner.intValue == 0
    }

    private struct Command {
        var fan: Int?
        var arguments: [String]
        var deadline: Date?
        var completion: (Bool) -> Void
    }
    private let queue = DispatchQueue(label: "fan-control.helper", qos: .userInitiated)
    private let lock = NSLock()
    private var pending: [Command] = []
    private var draining = false
    private var running: Process?

    func set(fan: Int, mode: Int, speed: Int?, completion: @escaping (Bool) -> Void) {
        var arguments = ["set", String(fan), String(mode)]
        if mode == 1, let speed { arguments.append(String(speed)) }
        enqueue(Command(fan: fan, arguments: arguments, completion: { success in DispatchQueue.main.async { completion(success) } }))
    }

    func reset(completion: @escaping (Bool) -> Void) {
        enqueue(Command(arguments: ["reset"], completion: { success in DispatchQueue.main.async { completion(success) } }))
    }

    func cancelPending() {
        lock.lock()
        let stale = pending
        pending.removeAll()
        lock.unlock()
        for item in stale { item.completion(false) }
    }

    private func enqueue(_ command: Command) {
        lock.lock()
        let stale = pending.filter { command.fan == nil || $0.fan == command.fan }
        pending.removeAll { command.fan == nil || $0.fan == command.fan }
        pending.append(command)
        let shouldStart = !draining
        draining = true
        lock.unlock()
        for item in stale { item.completion(false) }
        if shouldStart { queue.async { self.drain() } }
    }

    private func drain() {
        while true {
            lock.lock()
            guard !pending.isEmpty else {
                draining = false
                lock.unlock()
                return
            }
            let command = pending.removeFirst()
            lock.unlock()
            command.completion(run(command))
        }
    }

    private func run(_ command: Command) -> Bool {
        // Normal writes may spend several seconds waiting for thermalmonitord.
        // Only termination imposes a deadline; truncating regular writes at three
        // seconds would interrupt the helper's required handover delay.
        if let deadline = command.deadline, deadline <= Date() { return false }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: Self.path)
        process.arguments = command.arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }
        lock.lock()
        running = process
        do { try process.run() } catch {
            running = nil
            lock.unlock()
            return false
        }
        lock.unlock()
        let timeout = command.deadline.map { DispatchTime.now() + max(0, $0.timeIntervalSinceNow) }
            ?? DispatchTime.distantFuture
        let finished = exited.wait(timeout: timeout) == .success
        if !finished, process.isRunning {
            process.terminate()
            if exited.wait(timeout: .now() + 0.1) != .success {
                kill(process.processIdentifier, SIGKILL)
                process.waitUntilExit()
            }
        }
        lock.lock()
        running = nil
        lock.unlock()
        return finished && process.terminationStatus == 0
    }

    /// The main thread cannot wait for a main-queue completion while quitting.
    func resetAllSync(timeout: TimeInterval) -> Bool {
        let done = DispatchSemaphore(value: 0)
        let deadline = Date().addingTimeInterval(timeout)
        lock.lock()
        if let running, running.isRunning { running.terminate() }
        lock.unlock()
        var success = false
        enqueue(Command(arguments: ["reset"], deadline: deadline) {
            success = $0
            done.signal()
        })
        guard done.wait(timeout: .now() + max(0, deadline.timeIntervalSinceNow)) == .success else { return false }
        return success
    }
}
