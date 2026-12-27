import CoreModel
import SwiftUI
import YabaiUI

/// Sorting commits immediately. Cover display changes keep the sheet open.
public struct LibraryBrowseOptionsMenu: View {
    let state: LibraryBrowseControlsState
    let iconOnly: Bool
    let icon: AppIcons
    let catalogCommand: Bool
    let divided: Bool

    public init(state: LibraryBrowseControlsState, iconOnly: Bool = false, icon: AppIcons = .Tune,
                catalogCommand: Bool = false, divided: Bool = true) {
        self.state = state
        self.iconOnly = iconOnly
        self.icon = icon
        self.catalogCommand = catalogCommand
        self.divided = divided
    }

    @ViewBuilder private var catalogButton: some View {
        let order = state.catalogOrder
        LoopCatalogCommand(state.label, icon: order?.icon ?? (state.lockedOption == nil ? .Tune : .Lock),
                           prefix: order == nil ? nil : "Sort", active: state.selected, divided: divided, action: state.open)
            .accessibilityLabel(order == nil ? state.label : "Sort by \(state.label)")
            .accessibilityValue(order?.description ?? state.lockedOption?.label ?? "")
            .accessibilityHint("Open sort and display")
    }

    public var body: some View {
        Group {
            if iconOnly { AppIconButton(icon, label: "Sort and view: \(state.label)", action: state.open)
                .accessibilityValue(state.catalogOrder?.description ?? "") }
            else if catalogCommand { catalogButton }
            else { AppChip(state.label, selected: state.selected, leadingIcon: .Tune, onClick: state.open) }
        }.modifier(AppSideSheet(isPresented: Binding(get: { state.saved.expanded }, set: { state.saved.expanded = $0 }),
                   title: "Sort and display", height: .content, loop: true) {
            LibraryBrowseOptionsContent(state: state)
        } primaryAction: { LoopPrimaryAction("Done", icon: .Check, action: state.dismiss) })
    }
}
public struct LibraryBrowseOptionsContent: View {
    let state: LibraryBrowseControlsState
    let onSelection: () -> Void
    public init(state: LibraryBrowseControlsState, onSelection: @escaping () -> Void = {}) {
        self.state = state
        self.onSelection = onSelection
    }
    @Environment(\.loopColors) private var colors
    @Environment(\.dynamicTypeSize) private var type
    private var columns: Int { type >= .xxLarge ? 1 : 2 }

    private func choice(_ option: LibraryBrowseOption, in section: LibraryBrowseOptionSection) -> some View {
        let order = option.selected && section.id == "sort" ? state.catalogOrder?.description : nil
        return LoopChoice(option.label, icon: icon(option.id), selected: option.selected,
                          enabled: option.enabled, detail: order) {
            state.select(sectionID: section.id, optionID: option.id)
            onSelection()
        }
        .accessibilityValue(order ?? "")
        .accessibilityHint(order == nil ? "" : "Reverses the order")
    }

    private func icon(_ id: String) -> AppIcons {
        switch id {
        case "LAST_READ": .Clock
        case "TITLE", "Title": .FormatSize
        case "AUTHOR", "Author": .Author
        case "SERIES": .CollectionsBookmark
        case "PAGES": .Description
        case "ISSUE_COUNT": .Issues
        case "DATE_ADDED": .Date
        case "grid": .GridView
        default: .ViewList
        }
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            if let locked = state.lockedOption {
                AppSheetLabel(locked.sectionTitle)
                LoopChoice(locked.label, icon: .Keep, selected: true, enabled: false) {}
                    .padding(.horizontal, AppLayout.inset)
            } else {
                ForEach(Array(state.optionSections.enumerated()), id: \.offset) { _, section in
                    if state.optionSections.count > 1 { AppSheetLabel(section.title) }
                    ForEach(Array(stride(from: 0, to: section.options.count, by: columns)), id: \.self) { start in
                        HStack(spacing: AppLayout.headingGap) {
                            ForEach(section.options.dropFirst(start).prefix(columns), id: \.id) { option in
                                choice(option, in: section)
                            }
                        }
                    }.padding(.horizontal, AppLayout.inset)
                }
            }
            if state.showGridSizeOptions || state.showFadeReadItems {
                if state.lockedOption != nil || !state.optionSections.isEmpty { AppSheetDivider() }
                if state.viewSectionTitle != "View" { AppSheetLabel(state.viewSectionTitle) }
            }
            if state.showGridSizeOptions {
                LoopCoverScale(labels: LibraryCoverSize.allCases.map(\.label), index: Int(state.sliderPosition)) {
                    state.setCoverSize(position: Double($0))
                }.accessibilityIdentifier(LibraryGridSizeSliderTag).padding(.horizontal, AppLayout.inset)
            }
            if state.showFadeReadItems {
                AppSettingsRow(state.fadeReadItemsLabel, onClick: { state.setFadeReadItems(!state.fadeReadItems) },
                               showChevron: false, buttonLabel: state.fadeReadItemsLabel, trailing: {
                    AppSwitch(checked: state.fadeReadItems, label: state.fadeReadItemsLabel, onCheckedChange: nil)
                }).accessibilityValue(state.fadeReadItems ? "On" : "Off")
            }
            if state.showGridSizeOptions && state.onCoverAsPrintedChanged != nil {
                AppSheetDivider()
                Text("Cover shape").loopText(LoopControlType.label).foregroundStyle(colors.muted)
                    .padding(.horizontal, AppLayout.inset)
                AppSegmentedRow {
                    AppSegment("All the same", selected: !state.coverAsPrinted, loop: true) { state.setCoverAsPrinted(false) }
                    AppSegment("As printed", selected: state.coverAsPrinted, loop: true) { state.setCoverAsPrinted(true) }
                }.padding(.horizontal, AppLayout.inset)
            }
        }
    }
}
public typealias LibraryBrowseOptionsSelector = LibraryBrowseOptionsMenu
