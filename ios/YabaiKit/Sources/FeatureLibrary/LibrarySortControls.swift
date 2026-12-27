import CoreModel
import YabaiUI

public let LibraryGridSizeSliderTag = "library-grid-size-slider"

extension LibraryBrowseControlsState {
    public convenience init(sortMode: LibrarySortMode, sortReversed: Bool = false, gridCellSizeDp: Int = defaultLibraryGridCellSizeDp,
                            fadeReadItems: Bool = false, coverAsPrinted: Bool = false, showSortOptions: Bool = true,
                            availableSortModes: [LibrarySortMode] = LibrarySortMode.allCases, lockedSortLabel: String? = nil,
                            saved: LibraryBrowseControlsSavedState = .init(),
                            onSortModeChanged: @escaping (LibrarySortMode) -> Void = { _ in },
                            onGridCellSizeDpChanged: @escaping (Int) -> Void = { _ in },
                            onFadeReadItemsChanged: @escaping (Bool) -> Void = { _ in },
                            onCoverAsPrintedChanged: ((Bool) -> Void)? = nil) {
        self.init(label: "", selected: false, optionSections: [], gridCellSizeDp: gridCellSizeDp,
                  fadeReadItems: fadeReadItems, coverAsPrinted: coverAsPrinted, saved: saved,
                  onOptionSelected: { section, option in
                    if textEquals(section, "sort"), let mode = availableSortModes.first(where: { textEquals($0.rawValue, option) }) {
                        onSortModeChanged(mode)
                    }
                  }, onGridCellSizeDpChanged: onGridCellSizeDpChanged, onFadeReadItemsChanged: onFadeReadItemsChanged,
                  onCoverAsPrintedChanged: onCoverAsPrintedChanged)
        updateSort(sortMode: sortMode, sortReversed: sortReversed, showSortOptions: showSortOptions, availableSortModes: availableSortModes, lockedSortLabel: lockedSortLabel)
    }
    func updateSeriesOrder(_ series: LibrarySeriesGrid) {
        let options = (series.kind ?? .Issues).sortOptions(unreadFirst: series.unreadFirst)
        label = options.first(where: { $0.selected })?.label ?? "Unread first"
        sortReversed = false
        selected = !series.unreadFirst || fadeReadItems || sanitizeLibraryGridCellSizeDp(value: gridCellSizeDp) != defaultLibraryGridCellSizeDp
        lockedOption = nil
        optionSections = [.init(id: "series", title: "Sort by", options: options)]
    }

    public func updateSort(sortMode: LibrarySortMode, sortReversed: Bool = false, showSortOptions: Bool,
                           availableSortModes: [LibrarySortMode], lockedSortLabel: String?) {
        self.sortReversed = sortReversed
        label = lockedSortLabel != nil ? "Order" : showSortOptions ? sortMode.label : "View"
        selected = sanitizeLibraryGridCellSizeDp(value: gridCellSizeDp) != defaultLibraryGridCellSizeDp
            || fadeReadItems || (showSortOptions && (sortReversed || sortMode != defaultLibrarySortMode)) || lockedSortLabel != nil
        lockedOption = lockedSortLabel.map { .init(sectionTitle: "Order", label: $0) }
        optionSections = showSortOptions && lockedSortLabel == nil ? [
            .init(id: "sort", title: "Sort by", options: availableSortModes.map { .init(id: $0.rawValue, label: $0.label, selected: $0 == sortMode) })
        ] : []
    }
}

extension LibraryBrowseControlsState {
    var catalogOrder: (icon: AppIcons, description: String)? {
        guard lockedOption == nil,
              let selected = optionSections.first(where: { $0.id == "sort" })?.options.first(where: { $0.selected }),
              let mode = LibrarySortMode(rawValue: selected.id) else { return nil }
        let descending = mode == .DATE_ADDED || mode == .LAST_READ || mode == .ISSUE_COUNT
        let icon: AppIcons = descending != sortReversed ? .ArrowDownward : .ArrowUpward
        let words: String = switch mode {
        case .DATE_ADDED: sortReversed ? "Oldest first" : "Newest first"
        case .LAST_READ: sortReversed ? "Least recent first" : "Most recent first"
        case .ISSUE_COUNT: sortReversed ? "Fewest first" : "Most first"
        case .PAGES: sortReversed ? "Longest first" : "Shortest first"
        case .AUTHOR, .TITLE, .SERIES: sortReversed ? "Z to A" : "A to Z"
        }
        return (icon, words)
    }
}
