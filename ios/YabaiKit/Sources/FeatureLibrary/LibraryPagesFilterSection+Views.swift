import SwiftUI
import YabaiUI

public struct LibraryPagesFilterSection: View {
    let state: LibraryPagesFilterState
    public init(state: LibraryPagesFilterState) { self.state = state }
    public var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            AppSheetLabel("Pages", value: state.label)
            VStack(spacing: AppLayout.headingGap) {
                let highlighted = state.highlighted
                AppHistogram(counts: state.histogram.bars, highlighted: highlighted.first <= highlighted.last ? highlighted.first...highlighted.last : nil)
                AppRangeSlider(values: Binding(get: { Double(state.positions.lowerBound)...Double(state.positions.upperBound) },
                                               set: { try? state.drag(Float($0.lowerBound)...Float($0.upperBound)) }),
                               label: "Pages", valueRange: 0...Double(LibraryPagePositionEnd), onValueChangeFinished: { try? state.finishDrag() })
                AppSliderScale(marks: LibraryPageScaleMarks.map { (Double($0.0), $0.1) })
                HStack(spacing: AppLayout.gridGap) {
                    boundField(upper: false)
                    boundField(upper: true)
                }.padding(.top, AppLayout.headingGap)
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
        AppTextField(upper ? "To" : "From", value: Binding(get: { upper ? state.toText : state.fromText }, set: { state.setText($0, upper: upper) }),
                     placeholder: upper ? "No limit" : "0", numeric: true, onFocusChanged: { state.focus($0, upper: upper) },
                     singleLine: true, onSubmit: { state.focus(false, upper: upper) })
    }
}
