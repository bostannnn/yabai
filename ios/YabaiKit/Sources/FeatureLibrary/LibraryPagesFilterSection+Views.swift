import SwiftUI
import YabaiUI

public struct LibraryPagesFilterSection: View {
    @Environment(\.loopColors) private var colors
    let state: LibraryPagesFilterState
    public init(state: LibraryPagesFilterState) { self.state = state }
    public var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            VStack(spacing: AppLayout.headingGap) {
                HStack(alignment: .bottom, spacing: AppLayout.gridGap) {
                    boundField(upper: false)
                    boundField(upper: true)
                }
                let highlighted = state.highlighted
                let inset = AppLayout.sliderHandleWidth / 2
                // Keep the shared histogram geometry and mirror its slots in right-to-left layouts.
                HStack(spacing: AppHistogramDefaults.gap) {
                    ForEach(state.histogram.bars.indices, id: \.self) { index in
                        Rectangle().fill(index >= highlighted.first && index <= highlighted.last ? colors.action : colors.edge)
                    }
                }
                .frame(height: AppHistogramDefaults.height).padding(.horizontal, inset)
                .mask(AppHistogram(counts: state.histogram.bars, highlighted: nil))
                .accessibilityHidden(true)
                AppRangeSlider(values: Binding(get: { Double(state.positions.lowerBound)...Double(state.positions.upperBound) },
                                               set: { try? state.drag(Float($0.lowerBound)...Float($0.upperBound)) }),
                               label: "Pages", valueRange: 0...Double(LibraryPagePositionEnd), onValueChangeFinished: { try? state.finishDrag() })
                AppSliderScale(marks: LibraryPageScaleMarks.map { (Double($0.0), $0.1) })
            }.padding(.horizontal, AppLayout.inset)
            if state.showUnknown {
                AppSettingsRow("Include unknown length", supporting: libraryUnknownLengthText(count: state.histogram.unknown),
                               onClick: { state.setIncludeUnknown(state.range?.includeUnknown != true) }, enabled: state.range != nil,
                               showChevron: false, trailing: {
                    AppSwitch(checked: state.range?.includeUnknown == true, label: "Include unknown length", enabled: state.range != nil, onCheckedChange: nil)
                })
            } else { AppSheetSectionEnd() }
        }
    }
    private func boundField(upper: Bool) -> some View {
        AppTextField(upper ? "Maximum" : "Minimum", value: Binding(get: { upper ? state.toText : state.fromText }, set: { state.setText($0, upper: upper) }),
                     placeholder: upper ? "No limit" : "0", numeric: true, onFocusChanged: { state.focus($0, upper: upper) },
                     singleLine: true, onSubmit: { state.focus(false, upper: upper) })
    }
}
