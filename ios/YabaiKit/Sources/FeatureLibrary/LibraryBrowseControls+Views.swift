import SwiftUI
import YabaiUI

/// The Kotlin menu's public generic selector, presented as the phone's half-height sheet.
public struct LibraryBrowseOptionsMenu: View {
    let state: LibraryBrowseControlsState
    let iconOnly: Bool
    let icon: AppIcons
    public init(state: LibraryBrowseControlsState, iconOnly: Bool = false, icon: AppIcons = .Tune) { self.state = state; self.iconOnly = iconOnly; self.icon = icon }
    public var body: some View {
        Group {
            if iconOnly { AppIconButton(icon, label: "Sort and view: \(state.label)", action: state.open) }
            else { AppChip(state.label, selected: state.selected, leadingIcon: .Tune, onClick: state.open) }
        }.appSheet(isPresented: Binding(get: { state.saved.expanded }, set: { state.saved.expanded = $0 }),
                   title: "Sort and view", height: .half) {
            LibraryBrowseOptionsContent(state: state)
        }
    }
}
public struct LibraryBrowseOptionsContent: View {
    let state: LibraryBrowseControlsState
    public init(state: LibraryBrowseControlsState) { self.state = state }
    public var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            if let locked = state.lockedOption {
                AppSheetLabel(locked.sectionTitle)
                AppSettingsRow(locked.label, enabled: false, selected: true, showChevron: false, sheetValue: true, trailing: {
                    AppRoundCheck(checked: true)
                })
            } else {
                ForEach(Array(state.optionSections.enumerated()), id: \.offset) { _, section in
                    AppSheetLabel(section.title)
                    ForEach(Array(section.options.enumerated()), id: \.offset) { _, option in
                        AppSettingsRow(option.label, onClick: { state.select(sectionID: section.id, optionID: option.id) },
                                       enabled: option.enabled, showChevron: false, buttonLabel: option.label, sheetValue: true, trailing: {
                            AppRoundCheck(checked: option.selected)
                        }).accessibilityAddTraits(option.selected ? .isSelected : [])
                    }
                }
            }
            if state.showGridSizeOptions || state.showFadeReadItems {
                if state.lockedOption != nil || !state.optionSections.isEmpty { AppSheetDivider() }
                AppSheetLabel(state.viewSectionTitle)
            }
            if state.showGridSizeOptions {
                AppSheetLabel("Cover size", value: state.coverSize.label)
                AppSlider(value: Binding(get: { state.sliderPosition }, set: state.setCoverSize), label: "Cover size",
                          valueRange: 0...4, steps: 3)
                    .accessibilityValue(state.coverSize.label).accessibilityIdentifier(LibraryGridSizeSliderTag)
                    .padding(.horizontal, AppLayout.inset)
            }
            if state.showFadeReadItems {
                AppSettingsRow(state.fadeReadItemsLabel, onClick: { state.setFadeReadItems(!state.fadeReadItems) },
                               showChevron: false, buttonLabel: state.fadeReadItemsLabel, trailing: {
                    AppSwitch(checked: state.fadeReadItems, label: state.fadeReadItemsLabel, onCheckedChange: nil)
                }).accessibilityValue(state.fadeReadItems ? "On" : "Off")
            }
            if state.showGridSizeOptions && state.onCoverAsPrintedChanged != nil {
                AppSheetLabel("Cover shape")
                AppSegmentedRow {
                    AppSegment("All the same", selected: !state.coverAsPrinted) { state.setCoverAsPrinted(false) }
                    AppSegment("As printed", selected: state.coverAsPrinted) { state.setCoverAsPrinted(true) }
                }.padding(.horizontal, AppLayout.inset)
            }
            AppSheetSectionEnd()
        }
    }
}
public typealias LibraryBrowseOptionsSelector = LibraryBrowseOptionsMenu
