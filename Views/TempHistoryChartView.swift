import SwiftUI
import Charts

struct TempHistoryChartView: View, Equatable {
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.history == rhs.history }

    /// Read in `body`, so that the chart follows appearance changes although
    /// its history, the only value compared above, is still the same.
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    private let summaryLabelWidth: CGFloat = 74

    enum ChartSeries: Hashable {
        case sensor(TriggerRule.SensorType)
        case fanTarget
    }

    private enum TimeWindow: String, CaseIterable, Identifiable {
        case thirtyMinutes
        case oneHour
        case twoHours
        case twelveHours
        case twentyFourHours

        var id: String { rawValue }

        var interval: TimeInterval {
            switch self {
            case .thirtyMinutes: return 30 * 60
            case .oneHour: return 60 * 60
            case .twoHours: return 2 * 60 * 60
            case .twelveHours: return 12 * 60 * 60
            case .twentyFourHours: return 24 * 60 * 60
            }
        }

        var label: String {
            switch self {
            case .thirtyMinutes: return L10n.text("Last 30 min")
            case .oneHour: return L10n.text("Last hour")
            case .twoHours: return L10n.text("Last 2 hours")
            case .twelveHours: return L10n.text("Last 12 hours")
            case .twentyFourHours: return L10n.text("Last 24 hours")
            }
        }
    }

    let history: [TempRecord]

    @State private var hoveredTime: Date? = nil
    @AppStorage("temperatureHistoryDisplayWindow") private var timeWindowRawValue = TimeWindow.twoHours.rawValue
    @AppStorage("showCPUHistory") private var showCPUHistory = true
    @AppStorage("showGPUHistory") private var showGPUHistory = true
    @AppStorage("showBatteryHistory") private var showBatteryHistory = true
    @AppStorage("showFanTargetHistory") private var showFanTargetHistory = true

    struct ChartPoint: Identifiable {
        let id: String
        let series: ChartSeries
        let time: Date
        let value: Double
    }

    private var selectedTimeWindow: TimeWindow {
        TimeWindow(rawValue: timeWindowRawValue) ?? .twoHours
    }

    private var selectedSensors: [TriggerRule.SensorType] {
        var sensors: [TriggerRule.SensorType] = []
        if showCPUHistory { sensors.append(.cpu) }
        if showGPUHistory { sensors.append(.gpu) }
        if showBatteryHistory { sensors.append(.battery) }
        return sensors
    }

    // Creating a formatter is slow, and one is needed for every movement of the pointer.
    private static let timeFormatter = formatter("HH:mm")
    private static let dayTimeFormatter = formatter("MMM d HH:mm")

    private static func formatter(_ template: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter
    }

    private func timeText(_ time: Date) -> String {
        (selectedTimeWindow == .twentyFourHours ? Self.dayTimeFormatter : Self.timeFormatter).string(from: time)
    }

    private func seriesName(_ series: ChartSeries) -> String {
        switch series {
        case .sensor(let sensor): return sensor.displayName
        case .fanTarget: return L10n.text("Fan target")
        }
    }

    private func seriesColor(_ series: ChartSeries) -> Color {
        switch series {
        case .sensor(let sensor): return sensor.color
        case .fanTarget: return Color(nsColor: FanPalette.blue)
        }
    }

    private func value(for sensor: TriggerRule.SensorType, in record: TempRecord) -> Double? {
        switch sensor {
        case .cpu: return record.cpu
        case .gpu: return record.gpu
        case .battery: return record.battery
        }
    }

    private func points(
        for sensor: TriggerRule.SensorType,
        from windowStart: Date,
        through now: Date
    ) -> [ChartPoint] {
        history.compactMap { record in
            guard record.timestamp >= windowStart,
                  record.timestamp <= now,
                  let temperature = value(for: sensor, in: record) else {
                return nil
            }
            return ChartPoint(
                id: "\(record.id.uuidString)-\(sensor.rawValue)",
                series: .sensor(sensor),
                time: record.timestamp,
                value: temperature
            )
        }
    }

    private func fanTargetPoints(from windowStart: Date, through now: Date) -> [ChartPoint] {
        history.compactMap { record in
            guard record.timestamp >= windowStart,
                  record.timestamp <= now,
                  let targetPercent = record.fanTargetPercent,
                  (0.0...100.0).contains(targetPercent) else {
                return nil
            }
            return ChartPoint(
                id: "\(record.id.uuidString)-fan-target",
                series: .fanTarget,
                time: record.timestamp,
                value: targetPercent
            )
        }
    }

    private func points(
        for series: ChartSeries,
        from windowStart: Date,
        through now: Date
    ) -> [ChartPoint] {
        switch series {
        case .sensor(let sensor):
            return points(for: sensor, from: windowStart, through: now)
        case .fanTarget:
            return fanTargetPoints(from: windowStart, through: now)
        }
    }

    var body: some View {
        let _ = colorScheme
        let highContrast = contrast == .increased
        // The graph is a rolling window ending at the present moment, rather
        // than a calendar-day view beginning at midnight.
        let now = Date()
        let windowStart = now.addingTimeInterval(-selectedTimeWindow.interval)
        let displayedSeries = selectedSensors.map(ChartSeries.sensor)
            + (showFanTargetHistory ? [.fanTarget] : [])
        let pointsBySeries: [ChartSeries: [ChartPoint]] = Dictionary(
            uniqueKeysWithValues: displayedSeries.map { series in
                (series, points(for: series, from: windowStart, through: now))
            }
        )
        let allPoints = displayedSeries.flatMap { pointsBySeries[$0] ?? [] }
        let hoverPoints = hoveredTime.map { time in
            displayedSeries.compactMap { series in
                pointsBySeries[series]?.min {
                    abs($0.time.timeIntervalSince(time)) < abs($1.time.timeIntervalSince(time))
                }
            }
        } ?? []
        // This is the one values strip for the chart: live values normally,
        // or values at the inspected instant while the pointer is in the graph.
        let inspectionPoints = hoverPoints.isEmpty
            ? displayedSeries.compactMap { pointsBySeries[$0]?.last }
            : hoverPoints
        let chartScaleMaximum = max(
            105.0,
            ceil((allPoints.map(\.value).max() ?? 0.0) / 5.0) * 5.0
        )

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Temperature & fan target history")
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer()

                Picker("History duration", selection: $timeWindowRawValue) {
                    ForEach(TimeWindow.allCases) { window in
                        Text(window.label).tag(window.rawValue)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
                .help(L10n.text("Choose the rolling time range shown in the graph"))
            }

            HStack(spacing: 10) {
                Color.clear.frame(width: summaryLabelWidth, height: 1)
                sensorToggle(.cpu, isOn: $showCPUHistory)
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                sensorToggle(.gpu, isOn: $showGPUHistory)
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                sensorToggle(.battery, isOn: $showBatteryHistory)
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                fanTargetToggle
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            }
            // Match the inset of the value rows below so the columns line up.
            .padding(.horizontal, 8)

            if selectedSensors.isEmpty && !showFanTargetHistory {
                emptyState(
                    icon: "chart.xyaxis.line",
                    message: "Select one or more series to display their history."
                )
            } else if allPoints.isEmpty {
                emptyState(
                    icon: "chart.xyaxis.line",
                    message: "No temperature data recorded in this time range yet."
                )
            } else {
                HStack(spacing: 10) {
                    Text(verbatim: hoveredTime.map(timeText) ?? L10n.text("Now"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: summaryLabelWidth, alignment: .leading)

                    inspectionColumn(for: .sensor(.cpu), in: inspectionPoints)
                    inspectionColumn(for: .sensor(.gpu), in: inspectionPoints)
                    inspectionColumn(for: .sensor(.battery), in: inspectionPoints)
                    inspectionColumn(for: .fanTarget, in: inspectionPoints)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color.primary.opacity(0.06))
                .cornerRadius(6)

                HStack(spacing: 10) {
                    Text("Range")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(width: summaryLabelWidth, alignment: .leading)
                    periodRangeColumn(for: .sensor(.cpu), points: pointsBySeries[.sensor(.cpu)])
                    periodRangeColumn(for: .sensor(.gpu), points: pointsBySeries[.sensor(.gpu)])
                    periodRangeColumn(for: .sensor(.battery), points: pointsBySeries[.sensor(.battery)])
                    periodRangeColumn(for: .fanTarget, points: pointsBySeries[.fanTarget])
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.035))
                .cornerRadius(6)

                Text("Shared scale: temperature in °C; blue fan target in % (limited to 100%).")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Chart {
                    ForEach(selectedSensors, id: \.self) { sensor in
                        ForEach(pointsBySeries[.sensor(sensor)] ?? []) { point in
                            LineMark(
                                x: .value(L10n.text("Time"), point.time),
                                y: .value(L10n.text("Temperature"), point.value),
                                series: .value(L10n.text("Sensor"), sensor.displayName)
                            )
                            .foregroundStyle(sensor.color)
                            .interpolationMethod(.monotone)
                        }
                    }

                    if showFanTargetHistory {
                        ForEach(pointsBySeries[.fanTarget] ?? []) { point in
                            LineMark(
                                x: .value(L10n.text("Time"), point.time),
                                y: .value(L10n.text("Fan target"), point.value),
                                series: .value(L10n.text("Series"), L10n.text("Fan target"))
                            )
                            .foregroundStyle(Color(nsColor: FanPalette.blue))
                            .lineStyle(StrokeStyle(lineWidth: 2.2))
                            .interpolationMethod(.stepCenter)
                        }
                    }

                    if let hoveredTime {
                        RuleMark(x: .value(L10n.text("Time"), hoveredTime))
                            .foregroundStyle(Color.primary.opacity(highContrast ? 0.45 : 0.25))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                            .accessibilityHidden(true)

                        ForEach(hoverPoints) { point in
                            PointMark(
                                x: .value(L10n.text("Time"), point.time),
                                y: .value(seriesName(point.series), point.value)
                            )
                            .foregroundStyle(seriesColor(point.series))
                            .symbolSize(80)
                            .accessibilityHidden(true)
                        }
                    }
                }
                .chartXScale(domain: windowStart...now)
                .chartYScale(domain: 0.0...chartScaleMaximum)
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 6)) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.8))
                            .foregroundStyle(Color.primary.opacity(highContrast ? 0.28 : 0.14))
                        AxisTick(stroke: StrokeStyle(lineWidth: 0.8))
                            .foregroundStyle(Color.primary.opacity(highContrast ? 0.35 : 0.18))
                        AxisValueLabel(format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute())
                            .foregroundStyle(Color.secondary)
                            .font(.system(size: 10))
                    }
                }
                .chartYAxis {
                    AxisMarks(values: .stride(by: 5)) { value in
                        if let temperature = value.as(Double.self) {
                            let roundedTemperature = Int(temperature.rounded())
                            let isMajor = roundedTemperature.isMultiple(of: 10)
                            AxisGridLine(stroke: StrokeStyle(lineWidth: isMajor ? 0.9 : 0.4))
                                .foregroundStyle(Color.primary.opacity(isMajor ? (highContrast ? 0.32 : 0.18) : (highContrast ? 0.16 : 0.08)))
                            if isMajor {
                                AxisTick(stroke: StrokeStyle(lineWidth: 0.9))
                                    .foregroundStyle(Color.primary.opacity(highContrast ? 0.38 : 0.22))
                                AxisValueLabel {
                                    Text(verbatim: String(format: "%.0f", temperature))
                                        .foregroundColor(.secondary)
                                        .font(.system(size: 10))
                                        .padding(.leading, 3)
                                }
                            }
                        }
                    }
                }
                .chartOverlay { proxy in
                    GeometryReader { geometry in
                        let plotFrame: CGRect = {
                            if #available(macOS 14.0, *), let anchor = proxy.plotFrame {
                                return geometry[anchor]
                            }
                            return geometry[proxy.plotAreaFrame]
                        }()
                        Rectangle()
                            .fill(Color.clear)
                            .contentShape(Rectangle())
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        updateHoveredTime(at: value.location.x, in: plotFrame, using: proxy, from: allPoints)
                                    }
                                    .onEnded { _ in
                                        hoveredTime = nil
                                    }
                            )
                            .onContinuousHover { phase in
                                switch phase {
                                case .active(let location):
                                    updateHoveredTime(at: location.x, in: plotFrame, using: proxy, from: allPoints)
                                case .ended:
                                    hoveredTime = nil
                                }
                            }
                    }
                }
                .frame(height: 240)
            }
        }
        .card()
        .onChange(of: displayedSeries) { _ in
            hoveredTime = nil
        }
        .onChange(of: timeWindowRawValue) { _ in
            hoveredTime = nil
        }
    }

    private func sensorToggle(_ sensor: TriggerRule.SensorType, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            seriesLabel(sensor.displayName, icon: sensor.icon, color: sensor.color)
        }
        .toggleStyle(CheckboxToggleStyle())
        .help(L10n.format("Show %@ temperature in the graph", sensor.displayName))
    }

    private var fanTargetToggle: some View {
        Toggle(isOn: $showFanTargetHistory) {
            seriesLabel(L10n.text("Fan target"), icon: "fanblades", color: Color(nsColor: FanPalette.blue))
        }
        .toggleStyle(CheckboxToggleStyle())
        .help(L10n.text("Show the highest requested fan speed as a percentage"))
    }

    /// Only the icon is coloured: small text in these colours is hard to read on a light
    /// background.
    private func seriesLabel(_ title: String, icon: String, color: Color) -> some View {
        // Tighter than a `Label`, which would truncate the longer names in a narrow window.
        HStack(spacing: 4) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .accessibilityHidden(true)
            Text(verbatim: title)
        }
        .font(.system(size: 11, weight: .semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }

    private func emptyState(icon: String, message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundColor(.secondary)
                .accessibilityHidden(true)
            Text(L10n.text(message))
                .font(.system(size: 12))
                .foregroundColor(.secondary)
        }
        .frame(height: 72)
        .frame(maxWidth: .infinity)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
    }

    private func inspectionValue(_ point: ChartPoint) -> some View {
        columnValue(
            String(format: point.series == .fanTarget ? "%.1f%%" : "%.1f°C", point.value),
            series: point.series
        )
    }

    /// The checkboxes above already name the columns. Repeating the names here would
    /// truncate the values in a narrow window, so they are only spoken.
    private func columnValue(_ value: String, series: ChartSeries) -> some View {
        Text(verbatim: value)
            .font(.system(size: 11, weight: .semibold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .accessibilityLabel(seriesName(series))
            .accessibilityValue(value)
    }

    private func inspectionColumn(for series: ChartSeries, in points: [ChartPoint]) -> some View {
        Group {
            if let point = points.first(where: { $0.series == series }) {
                inspectionValue(point)
            } else {
                Color.clear
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    }

    private func periodRangeColumn(for series: ChartSeries, points: [ChartPoint]?) -> some View {
        Group {
            if let points, !points.isEmpty {
                periodRange(series: series, points: points)
            } else {
                Color.clear
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    }

    private func periodRange(series: ChartSeries, points: [ChartPoint]) -> some View {
        let minimum = points.map(\.value).min() ?? 0
        let maximum = points.map(\.value).max() ?? 0
        let unit = series == .fanTarget ? "%" : "°C"

        return columnValue(String(format: "%.1f–%.1f%@", minimum, maximum, unit), series: series)
    }

    private func updateHoveredTime(
        at xPosition: CGFloat,
        in plotFrame: CGRect,
        using proxy: ChartProxy,
        from points: [ChartPoint]
    ) {
        let plotX = xPosition - plotFrame.origin.x
        guard plotX >= 0, plotX <= plotFrame.width,
              let date: Date = proxy.value(atX: plotX) else {
            if hoveredTime != nil { hoveredTime = nil }
            return
        }
        let nearest = points.min {
            abs($0.time.timeIntervalSince(date)) < abs($1.time.timeIntervalSince(date))
        }?.time
        if nearest != hoveredTime {
            hoveredTime = nearest
        }
    }
}
