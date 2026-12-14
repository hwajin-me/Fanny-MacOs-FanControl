// Uses synthetic readings and AppKit layout only. Never starts the app or its helper.
import Combine
import AppKit
import SwiftUI

@main
struct MenuTests {
    @MainActor static func main() {
        DashboardTests.run()
        PowerTests.run()
        let readings = FanViewModel.MenuReadings()
        let parent = NSMenu(), child = NSMenu()
        let initial = FanViewModel.Reading(temperatures: [.cpu: 99])
        let latest = FanViewModel.Reading(temperatures: [.gpu: 100])
        readings.update(initial)
        var updates = 0
        let observation = readings.$value.dropFirst().sink { _ in updates += 1 }
        readings.track(parent, open: true)
        readings.track(child, open: true)
        for i in 0..<1000 {
            readings.update(.init(temperatures: [.cpu: Double(i % 100)]))
        }
        precondition(updates == 0 && readings.value == initial)
        readings.track(child, open: false)
        readings.update(latest)
        precondition(readings.isTracking && readings.value == initial)
        readings.track(parent, open: false)
        readings.update(latest)
        precondition(!readings.isTracking && readings.value == latest)
        precondition(updates == 1)
        observation.cancel()
        print("ok   1000 tracking updates, zero publications while open, one on close")
        print("ok   nested menu preserves readings until final close")

        var options = MenuBarOptions()
        options.showsCPU = true
        options.showsGPU = true
        options.showsBattery = true
        let cache = MenuBarOptions.WidthCache()
        for format in MenuBarSpeedFormat.allCases {
            options.speedFormat = format
            for source in MenuBarFanSource.allCases {
                options.fanSource = source
                var widths = Set<CGFloat>()
                for rpm in [0, 999, 1000, 5999, 6000, 9999, 10001] {
                    let fans = [rpm, 1000].enumerated().map { i, speed in
                        FanJSON(id: i, name: "Fan", currentSpeed: speed, minSpeed: 0,
                                maxSpeed: i == 0 ? 9999 : 10000, targetSpeed: speed, mode: 0)
                    }
                    let temperatures: [TriggerRule.SensorType: Double] = rpm == 0 ? [:] :
                        [.cpu: rpm < 1000 ? 99 : 100, .gpu: 9, .battery: 38]
                    let reading = FanViewModel.Reading(fans: fans, temperatures: temperatures)
                    let content = options.content(for: reading, cache: cache)
                    precondition(content.widthSample == options.title(fans: fans, temperatures: [:], measuring: true))
                    for icon in [MenuBarIcon.dot, .fan] {
                        let image = MenuBarIconRenderer.image(for: icon, color: nil)
                        let view = MenuBarLabelContent(image: image, title: content.title, widthSample: content.widthSample)
                        widths.insert(NSHostingView(rootView: view.fixedSize()).fittingSize.width)
                    }
                }
                precondition(widths.count == 1 && widths.first! > 0, "Width changed: \(format) \(source) \(widths)")
            }
        }
        print("ok   stable menu width across all speed formats and fan sources")
        options.speedFormat = .full
        options.fanSource = .all
        let fans = [0, 1].map { FanJSON(id: $0, name: "Fan", currentSpeed: 3000,
            minSpeed: 1200, maxSpeed: 6000, targetSpeed: 3000, mode: 0) }
        let inputs = (0..<100).map { i in
            FanViewModel.Reading(fans: fans, temperatures: [.cpu: Double(i), .gpu: 55, .battery: 34])
        }
        for reading in inputs {
            let sample = cache.sample(for: options, fans: reading.fans)
            precondition(sample == options.title(fans: reading.fans, temperatures: [:], measuring: true))
        }
        options.showsGPU = false
        precondition(cache.sample(for: options, fans: []) == options.title(fans: [], temperatures: [:], measuring: true))
        options.showsGPU = true
        if CommandLine.arguments.contains("--benchmark") {
            // Compare identical changing readings in the same process, alternating order.
            func measure(_ reuse: Bool) -> (Double, Int) {
                var count = 0
                let start = ProcessInfo.processInfo.systemUptime
                for _ in 0..<20 {
                    for reading in inputs {
                        let content = options.content(for: reading, cache: reuse ? cache : MenuBarOptions.WidthCache())
                        count += (content.title?.utf8.count ?? 0) + (content.widthSample?.utf8.count ?? 0)
                    }
                }
                return ((ProcessInfo.processInfo.systemUptime - start) * 500, count)
            }
            var cold = [Double](), warm = [Double]()
            for i in 0..<7 {
                let first = measure(i.isMultiple(of: 2))
                let second = measure(!i.isMultiple(of: 2))
                precondition(first.1 == second.1)
                cold.append(i.isMultiple(of: 2) ? second.0 : first.0)
                warm.append(i.isMultiple(of: 2) ? first.0 : second.0)
            }
            print("median microseconds/label: cold \(cold.sorted()[3]), cached \(warm.sorted()[3])")
        }
    }
}
