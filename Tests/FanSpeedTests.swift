import XCTest

final class FanSpeedTests: XCTestCase {
    private func fan(_ id: Int, min: Int = 1000, max: Int = 5000, mode: Int = 0) -> FanJSON {
        FanJSON(id: id, name: "Test", currentSpeed: 2000, minSpeed: min,
                maxSpeed: max, targetSpeed: 2000, mode: mode)
    }

    private var pair: [FanJSON] { [fan(3), fan(7, min: 1500, max: 6500)] }

    private func writes(_ fraction: Double, linked: Bool = false,
                        current: [FanJSON]? = nil) throws -> [Int: Int] {
        let request = try XCTUnwrap(FanSpeedRequest(fanID: 7, fraction: fraction, linked: linked,
                                                    authorized: true, fans: pair))
        XCTAssertEqual(request.keepsManual, linked)
        var recorded: [Int: Int] = [:]
        request.apply(to: current ?? pair) { id, rpm in
            XCTAssertNil(recorded.updateValue(rpm, forKey: id), "Duplicate write to fan \(id)")
        }
        return recorded
    }

    func testIndependentSliderPreservesPrecisionAndSelectsByID() throws {
        XCTAssertEqual(try writes(0.334), [7: 3170])
        XCTAssertEqual(try writes(0.5, current: [fan(7, min: 1499, max: 5348)]), [7: 3424])
    }

    func testLinkedSliderRoundsDisplayedPercentBeforeMappingEachRange() throws {
        XCTAssertEqual(try writes(0.334, linked: true), [3: 2320, 7: 3150])
        XCTAssertEqual(try writes(0.335, linked: true), [3: 2360, 7: 3200])
    }

    func testAllWholePercentagesStayWithinEachFanRange() throws {
        for percent in 0...100 {
            XCTAssertEqual(try writes(Double(percent) / 100, linked: true),
                           [3: 1000 + 40 * percent, 7: 1500 + 50 * percent])
        }
    }

    func testOutOfRangeInputClampsBeforeRounding() throws {
        XCTAssertEqual(try writes(-1), [7: 1500])
        XCTAssertEqual(try writes(1.1), [7: 6500])
        XCTAssertEqual(try writes(.greatestFiniteMagnitude, linked: true), [3: 5000, 7: 6500])
        XCTAssertEqual(try writes(0.8, current: [fan(7, min: 1800, max: 1500)]), [7: 1800])
    }

    func testInvalidRequestsCannotStartHandoff() {
        for linked in [true, false] {
            for value in [Double.nan, .infinity, -.infinity] {
                XCTAssertNil(FanSpeedRequest(fanID: 7, fraction: value, linked: linked, authorized: true, fans: pair))
            }
            XCTAssertNil(FanSpeedRequest(fanID: 7, fraction: 0.5, linked: linked, authorized: false, fans: pair))
            XCTAssertNil(FanSpeedRequest(fanID: 0, fraction: 0.5, linked: linked, authorized: true, fans: pair))
            XCTAssertNil(FanSpeedRequest(fanID: 7, fraction: 0.5, linked: linked, authorized: true, fans: []))
        }
    }

    func testDelayedActionUsesLatestReadingsAndSkipsRemovedFans() throws {
        XCTAssertEqual(try writes(0.5, current: [fan(3)]), [:])
        XCTAssertEqual(try writes(0.5, linked: true, current: [fan(3, max: 7000)]), [3: 4000])
        let single = try XCTUnwrap(FanSpeedRequest(fanID: 3, fraction: 0.5, linked: false,
                                                   authorized: true, fans: [fan(3)]))
        XCTAssertTrue(single.keepsManual)
    }

    func testStaleCompletionCannotOverrideNewMode() {
        var feedback = FanModeFeedback.empty
        let old = feedback.begin(ids: [3], mode: 1)
        let latest = feedback.begin(ids: [3], mode: 0)
        XCTAssertEqual(feedback.takeQueued().map(\.mode), [0])
        XCTAssertTrue(feedback.takeQueued().isEmpty)
        feedback.completed(3, request: old, success: false, now: 1)
        XCTAssertEqual(feedback[3], 0)
        feedback.completed(3, request: latest, success: true, now: 2)
        feedback.confirm([fan(3)], now: 2)
        XCTAssertNil(feedback[3])
        XCTAssertTrue(feedback.failed.isEmpty)
    }

    func testLinkedFailureAndLateReadbackRecoverIndependently() {
        var feedback = FanModeFeedback.empty
        let request = feedback.begin(ids: [3, 7], mode: 1)
        feedback.completed(3, request: request, success: false, now: 10)
        feedback.completed(7, request: request, success: true, now: 10)
        feedback.confirm(pair, now: 11.99)
        XCTAssertEqual(feedback.failed, [3])
        XCTAssertEqual(feedback[7], 1)
        feedback.confirm(pair, now: 12)
        XCTAssertEqual(feedback.failed, [3, 7])
        XCTAssertFalse(feedback.isSettling)
        feedback.confirm([fan(7, mode: 1)], now: 13)
        XCTAssertEqual(feedback.failed, [3])
    }
}
