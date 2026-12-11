import CoreModel

public let LibraryGridSizeSliderTag = "library-grid-size-slider"

extension LibraryBrowseControlsState {
    public convenience init(sortMode: LibrarySortMode, gridCellSizeDp: Int = defaultLibraryGridCellSizeDp,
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
        updateSort(sortMode: sortMode, showSortOptions: showSortOptions, availableSortModes: availableSortModes, lockedSortLabel: lockedSortLabel)
    }
    public func updateSort(sortMode: LibrarySortMode, showSortOptions: Bool,
                           availableSortModes: [LibrarySortMode], lockedSortLabel: String?) {
        label = lockedSortLabel != nil ? "Order" : showSortOptions ? sortMode.label : "View"
        selected = sanitizeLibraryGridCellSizeDp(value: gridCellSizeDp) != defaultLibraryGridCellSizeDp
            || fadeReadItems || (showSortOptions && sortMode != defaultLibrarySortMode) || lockedSortLabel != nil
        lockedOption = lockedSortLabel.map { .init(sectionTitle: "Order", label: $0) }
        optionSections = showSortOptions && lockedSortLabel == nil ? [
            .init(id: "sort", title: "Sort by", options: availableSortModes.map { .init(id: $0.rawValue, label: $0.label, selected: $0 == sortMode) })
        ] : []
    }
}
