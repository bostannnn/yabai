import CoreModel
import Foundation
import SwiftUI
import YabaiUI

struct JournalAurora: View {
    @Environment(\.loopColors) private var colors
    @State private var selectedHour: Int?
    @State private var plotWidth: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var typeSize
    let hours: [JournalTimeBucket]
    let pace: String?
    var body: some View {
        if let peak = hours.max(by: { $0.totalMillis < $1.totalMillis }), peak.totalMillis > 0 {
            let chosen = hours.first { $0.key == selectedHour } ?? peak
            let total = journalOverviewDuration(hours.reduce(Int64.zero) { $0 + $1.totalMillis })
            AppPanel {
                VStack(alignment: .leading, spacing: AppLayout.headingGap) {
                    Text("Reading time").loopText(LoopType.action).accessibilityAddTraits(.isHeader)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .lastTextBaseline) {
                            duration(total).fixedSize()
                            Spacer()
                            if let pace { Text(pace).loopText(LoopType.caption).multilineTextAlignment(.trailing) }
                        }
                        VStack(alignment: .leading) {
                            duration(total)
                            if let pace { Text(pace).loopText(LoopType.caption) }
                        }
                    }
                    HStack {
                        Text("By hour").loopText(LoopType.action)
                        Spacer()
                        JournalDetailsButton(title: "By hour") {
                            JournalBreakdown(hours.map { bucket in
                                JournalValue(label: bucket.hourRange, amount: bucket.totalMillis) {
                                    selectedHour = bucket.key
                                }
                            })
                        }
                    }
                    hourlyPlot(peak: peak.totalMillis, selected: chosen.key)
                    AppDivider()
                    JournalValueRow(label: (chosen.key == peak.key ? "Peak · " : "") + chosen.hourRange,
                                    value: selectedHour == nil ? journalOverviewDuration(chosen.totalMillis)
                                        : exactJournalTime(chosen.totalMillis))
                }.padding(AppLayout.gridGap).foregroundStyle(colors.onBackground)
                    .background { AppJournalLight(calendar: false) }
                    .onChange(of: hours) { _, _ in selectedHour = nil }
            }
        }
    }

    private func select(at x: CGFloat) {
        if let index = journalHourIndex(x: x, width: plotWidth, count: hours.count) {
            selectedHour = hours[index].key
        }
    }

    private func hourlyPlot(peak: Int64, selected: Int) -> some View {
        let ticks = journalHourTicks(peak)
        return HStack(alignment: .top, spacing: AppLayout.headingGap) {
            if !ticks.isEmpty && typeSize < .xxxLarge {
                VStack(alignment: .trailing, spacing: .zero) {
                    ForEach(ticks, id: \.self) { tick in
                        Text(tick).appTextStyle(DesignTokens.Typography.labelSmall).monospacedDigit()
                        if tick != "0" { Spacer(minLength: .zero) }
                    }
                    Text("00:00").appTextStyle(DesignTokens.Typography.labelSmall).hidden()
                        .padding(.top, AppLayout.headingGap)
                }.accessibilityHidden(true)
            }
            VStack(spacing: AppLayout.headingGap) {
                AppJournalBarChart(values: hours.map { Double($0.totalMillis) },
                    labels: [],
                    highlighted: hours.map { $0.key == selected }, highlightColor: .tertiary,
                    gap: AppLayout.smallGap, description: journalReadingHoursLabel(hours), hourly: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { plotWidth = $0 }
                    .contentShape(Rectangle())
                    .onTapGesture { location in select(at: location.x) }
                    .simultaneousGesture(DragGesture(minimumDistance: AppLayout.actionGap).onChanged { drag in
                        if abs(drag.translation.width) > abs(drag.translation.height) {
                            select(at: drag.location.x)
                        }
                    })
                    .accessibilityValue(hours.first(where: { $0.key == selected }).map {
                        $0.hourRange + ", " + exactJournalTime($0.totalMillis)
                    } ?? "")
                    .accessibilityAdjustableAction { direction in
                        guard let index = hours.firstIndex(where: { $0.key == selected }) else { return }
                        switch direction {
                        case .increment: selectedHour = hours[min(index + 1, hours.count - 1)].key
                        case .decrement: selectedHour = hours[max(index - 1, 0)].key
                        @unknown default: break
                        }
                    }
                    .background {
                        Canvas { context, size in
                            var guides = Path()
                            for y in [CGFloat.zero, size.height / 2, size.height] {
                                guides.move(to: CGPoint(x: 0, y: y))
                                guides.addLine(to: CGPoint(x: size.width, y: y))
                            }
                            context.stroke(guides, with: .color(colors.hair),
                                style: StrokeStyle(lineWidth: AppLayout.hairline,
                                                   dash: [AppLayout.smallGap, AppLayout.tinyGap]))
                        }
                    }
                HStack(spacing: .zero) {
                    ForEach(typeSize.isAccessibilitySize ? [0, 12, 24] : [0, 6, 12, 18, 24], id: \.self) { hour in
                        if hour != 0 { Spacer(minLength: .zero) }
                        Text(String(format: "%02d:00", hour)).appTextStyle(DesignTokens.Typography.labelSmall)
                            .monospacedDigit()
                    }
                }.accessibilityHidden(true)
            }
        }.fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func duration(_ text: String) -> some View {
        if typeSize.isAccessibilitySize {
            Text(text).loopText(LoopReadingLayout.title).monospacedDigit()
        } else {
            HStack(alignment: .lastTextBaseline, spacing: AppLayout.tinyGap) {
                ForEach(Array(text.split(separator: " ").enumerated()), id: \.offset) { index, part in
                    let size: CGFloat = index == 0 ? (text.count > 6 ? 48 : 60) : (part.first?.isNumber == true ? 28 : 20)
                    Text(String(part)).loopText(LoopReadingLayout.title.adjusted(size: size, lineHeight: size + 2))
                        .monospacedDigit()
                }
            }.accessibilityElement(children: .ignore).accessibilityLabel(text)
        }
    }
}

extension JournalTimeBucket {
    var hourRange: String { String(format: "%02d:00–%02d:00", key, key + 1) }
}

func journalHourIndex(x: CGFloat, width: CGFloat, count: Int) -> Int? {
    guard x.isFinite, width.isFinite, width > 0, count > 0 else { return nil }
    let fraction = max(0, min(x, width)) / width
    return min(count - 1, Int(fraction * CGFloat(count)))
}

func journalHourTicks(_ peak: Int64) -> [String] {
    guard peak >= 1_000 else { return [] }
    let (unit, suffix): (Double, String) = peak >= 3_600_000 ? (3_600_000, "h")
        : peak >= 60_000 ? (60_000, "m") : (1_000, "s")
    let top = Double(peak) / unit
    func label(_ value: Double) -> String {
        String(format: "%.1f", value).replacingOccurrences(of: ".0", with: "") + suffix
    }
    return [label(top), label(top / 2), "0"]
}

func journalOverviewDuration(_ millis: Int64) -> String {
    if millis <= 0 { return "0 sec" }
    if millis < 1_000 { return "<1 sec" }
    if millis < 60_000 { return "\(millis / 1_000) sec" }
    return formatJournalMinutes(millis).replacingOccurrences(of: " 0 min", with: "", options: .literal)
}

func exactJournalTime(_ millis: Int64) -> String {
    let seconds = millis / 1000
    return String(format: "%lld:%02lld:%02lld", seconds / 3600, seconds / 60 % 60, seconds % 60)
}

struct JournalChartPanel: View {
    let chart: JournalChartData
    let rows: () -> JournalBreakdown
    var body: some View {
        AppPanel {
            VStack(alignment: .leading, spacing: AppLayout.gridGap) {
                HStack {
                    JournalSectionHeader(title: chart.title, summary: chart.summary)
                    JournalDetailsButton(title: chart.title, rows: rows)
                }
                AppJournalBarChart(values: chart.values, labels: chart.labels, highlighted: chart.highlighted,
                                   highlightColor: chart.highlightColor, gap: chart.gap, description: chart.description)
            }.padding(AppLayout.inset)
        }
    }
}

struct JournalBreakdownPresented: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

private struct JournalDetailsButton: View {
    @Environment(\.loopColors) private var colors
    @State private var details = false
    let title: String
    @State private var pending: (() -> Void)?
    let rows: () -> JournalBreakdown
    var body: some View {
        AppTextButton(contentColor: colors.onBackground, action: { details = true }) {
            HStack(spacing: AppLayout.tinyGap) {
                Text("Details").loopText(LoopType.caption)
                AppIcon(.NavigateNext, size: AppLayout.smallIcon)
            }
        }
            .preference(key: JournalBreakdownPresented.self, value: details)
            .accessibilityLabel("Details, \(title)")
            .modifier(AppSideSheet(isPresented: $details, title: title,
                onDismiss: {
                    // Let the chart sheet finish dismissing before presenting a reading day.
                    let action = pending
                    pending = nil
                    action?()
                }, loop: true) {
                    // The sheet already owns presentation. Checking the captured state here
                    // can hide the breakdown when SwiftUI builds the first sheet content.
                    JournalBreakdownRows(data: rows()) { action in
                        pending = action
                        details = false
                    }
                })
    }
}

private struct JournalValueRow: View {
    @Environment(\.loopColors) private var colors
    let label: String
    let value: String
    var body: some View {
        HStack(spacing: AppLayout.headingGap) {
            RoundedRectangle(cornerRadius: AppLayout.tinyGap)
                .fill(colors.journalPeak)
                .frame(width: AppLayout.headingGap, height: AppLayout.headingGap)
                .accessibilityHidden(true)
            Text(label).loopText(LoopType.caption)
            Spacer()
            Text(value).monospacedDigit().loopText(LoopType.action).foregroundStyle(colors.journalPeak)
        }.padding(.vertical, AppLayout.headingGap).accessibilityElement(children: .combine)
    }
}
