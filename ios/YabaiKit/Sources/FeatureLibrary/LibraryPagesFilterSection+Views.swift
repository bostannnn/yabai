import SwiftUI
import YabaiUI

public struct LibraryPagesFilterSection: View {
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.loopColors) private var colors
    let shownCount: Int?
    let state: LibraryPagesFilterState
    public init(state: LibraryPagesFilterState, shownCount: Int? = nil) { self.state = state; self.shownCount = shownCount }
    var slider: AppRangeSlider {
        AppRangeSlider(values: Binding(get: { Double(state.positions.lowerBound)...Double(state.positions.upperBound) },
                                      set: { try? state.drag(Float($0.lowerBound)...Float($0.upperBound)) }),
                       label: "Pages", valueRange: 0...Double(LibraryPagePositionEnd), steps: LibraryPagePositionEnd - 1,
                       boundDescription: { upper in
            guard let pages = upper ? state.shownRange?.max : state.shownRange?.min else { return "Any" }
            return pages == 1 ? "1 page" : "\(pages.formatted()) pages"
        }, onCancel: state.cancelDrag, onValueChangeFinished: { try? state.finishDrag() })
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            VStack(spacing: AppLayout.headingGap) {
                let fields = size.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing: AppLayout.headingGap))
                    : AnyLayout(HStackLayout(alignment: .bottom, spacing: AppLayout.sectionGap))
                fields {
                    boundField(upper: false)
                    boundField(upper: true)
                }
                let highlighted = state.highlighted
                AppHistogram(counts: state.histogram.bars,
                             highlighted: highlighted.first <= highlighted.last ? highlighted.first...highlighted.last : nil)
                    .padding(.top, AppLayout.gridGap)
                slider
                AppSliderScale(marks: LibraryPageScaleMarks.map { (Double($0.0), $0.1) })
                if let shownCount {
                    Text(bookCountLabel(count: shownCount)).loopText(LoopControlType.label)
                        .foregroundStyle(colors.action).frame(maxWidth: .infinity)
                }
            }.padding(.horizontal, AppLayout.inset)
            if state.showUnknown {
                AppSettingsRow("Include unknown length", supporting: libraryUnknownLengthText(count: state.histogram.unknown),
                               onClick: { state.setIncludeUnknown(state.range?.includeUnknown != true) }, enabled: state.range != nil,
                               showChevron: false, buttonLabel: state.unknownLabel, trailing: {
                    AppSwitch(checked: state.range?.includeUnknown == true, label: "Include unknown length", enabled: state.range != nil, onCheckedChange: nil)
                }).appAccessibleSwitch(state.unknownLabel, isOn: Binding(
                    get: { state.range?.includeUnknown == true }, set: state.setIncludeUnknown
                ), enabled: state.range != nil)
            } else { AppSheetSectionEnd() }
        }
    }
    private func boundField(upper: Bool) -> some View {
        LoopNumberField(upper ? "Maximum" : "Minimum",
                        value: Binding(get: { upper ? state.toText : state.fromText },
                                       set: { state.setText($0, upper: upper) }),
                        placeholder: upper ? "Any" : "0",
                        onFocusChanged: { state.focus($0, upper: upper) }).id(upper)
    }
}
