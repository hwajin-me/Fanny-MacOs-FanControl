import XCTest

final class FanControlTests: XCTestCase {
    // Keep each standalone suite isolated, including its exit code and global state.
    private func runSuite(_ name: String) throws {
        let products = Bundle(for: Self.self).bundleURL.deletingLastPathComponent()
        let process = Process()
        process.executableURL = products.appendingPathComponent(name)
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0, String(decoding: data, as: UTF8.self))
    }

    func testRules() throws { try runSuite("rule-tests") }
    func testSync() throws { try runSuite("sync-tests") }
    func testUpdates() throws { try runSuite("update-tests") }
    func testStatus() throws { try runSuite("status-tests") }
    func testMenu() throws { try runSuite("menu-tests") }
}
