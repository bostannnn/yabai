import CoreModel
import Foundation
import Observation

public struct LibraryBrowseOption: Hashable, Sendable {
    public var id: String
    public var label: String
    public var selected: Bool
    public var enabled: Bool
    public init(id: String, label: String, selected: Bool, enabled: Bool = true) {
        self.id = id; self.label = label; self.selected = selected; self.enabled = enabled
    }
    public static func == (a: Self, b: Self) -> Bool {
        textEquals(a.id, b.id) && textEquals(a.label, b.label) && a.selected == b.selected && a.enabled == b.enabled
    }
    public func hash(into h: inout Hasher) { h.combine(textKey(id)); h.combine(textKey(label)); h.combine(selected); h.combine(enabled) }
}
public struct LibraryBrowseOptionSection: Hashable, Sendable {
    public var id: String
    public var title: String
    public var options: [LibraryBrowseOption]
    public init(id: String, title: String, options: [LibraryBrowseOption]) { self.id = id; self.title = title; self.options = options }
    public static func == (a: Self, b: Self) -> Bool { textEquals(a.id, b.id) && textEquals(a.title, b.title) && a.options == b.options }
    public func hash(into h: inout Hasher) { h.combine(textKey(id)); h.combine(textKey(title)); h.combine(options) }
}
public struct LibraryBrowseLockedOption: Hashable, Sendable {
    public let sectionTitle: String
    public let label: String
    public init(sectionTitle: String, label: String) { self.sectionTitle = sectionTitle; self.label = label }
    public static func == (a: Self, b: Self) -> Bool { textEquals(a.sectionTitle, b.sectionTitle) && textEquals(a.label, b.label) }
    public func hash(into h: inout Hasher) { h.combine(textKey(sectionTitle)); h.combine(textKey(label)) }
}
public struct LibraryBrowseControlsSavedState: Codable, Equatable, Sendable {
    public var expanded: Bool
    public init(expanded: Bool = false) { self.expanded = expanded }
}

/// The generic selector also serves shelf/list ordering by section and option id.
@MainActor @Observable public final class LibraryBrowseControlsState {
    public var saved: LibraryBrowseControlsSavedState
    public var label: String
    public var selected: Bool
    var sortReversed = false
    public var optionSections: [LibraryBrowseOptionSection]
    public var lockedOption: LibraryBrowseLockedOption?
    public private(set) var gridCellSizeDp: Int
    public private(set) var fadeReadItems: Bool
    public private(set) var coverAsPrinted: Bool
    public var showFadeReadItems: Bool
    public var showGridSizeOptions: Bool
    public var viewSectionTitle = "View"
    public var fadeReadItemsLabel = "Fade read books"
    @ObservationIgnored public var onOptionSelected: (String, String) -> Void
    @ObservationIgnored public var onGridCellSizeDpChanged: (Int) -> Void
    @ObservationIgnored public var onFadeReadItemsChanged: (Bool) -> Void
    @ObservationIgnored public var onCoverAsPrintedChanged: ((Bool) -> Void)?
    @ObservationIgnored public var onViewModeChanged: (LibraryViewMode) -> Void = { _ in }
    public init(label: String, selected: Bool, optionSections: [LibraryBrowseOptionSection],
                gridCellSizeDp: Int, fadeReadItems: Bool, coverAsPrinted: Bool = false,
                lockedOption: LibraryBrowseLockedOption? = nil, showFadeReadItems: Bool = true,
                showGridSizeOptions: Bool = true, saved: LibraryBrowseControlsSavedState = .init(),
                onOptionSelected: @escaping (String, String) -> Void,
                onGridCellSizeDpChanged: @escaping (Int) -> Void, onFadeReadItemsChanged: @escaping (Bool) -> Void,
                onCoverAsPrintedChanged: ((Bool) -> Void)? = nil) {
        self.label = label; self.selected = selected; self.optionSections = optionSections
        self.gridCellSizeDp = gridCellSizeDp; self.fadeReadItems = fadeReadItems; self.coverAsPrinted = coverAsPrinted
        self.lockedOption = lockedOption; self.showFadeReadItems = showFadeReadItems; self.showGridSizeOptions = showGridSizeOptions
        self.saved = saved; self.onOptionSelected = onOptionSelected; self.onGridCellSizeDpChanged = onGridCellSizeDpChanged
        self.onFadeReadItemsChanged = onFadeReadItemsChanged; self.onCoverAsPrintedChanged = onCoverAsPrintedChanged
    }
    public var coverSize: LibraryCoverSize { .of(gridCellSizeDp: gridCellSizeDp) }
    public var sliderPosition: Double { Double(LibraryCoverSize.allCases.firstIndex(of: coverSize) ?? 3) }
    public func open() { saved.expanded = true }
    public func dismiss() { saved.expanded = false }
    public func select(sectionID: String, optionID: String) {
        guard lockedOption == nil,
              let section = optionSections.first(where: { textEquals($0.id, sectionID) }),
              let option = section.options.first(where: { textEquals($0.id, optionID) }), option.enabled else { return }
        if catalogOrder == nil { dismiss() }
        onOptionSelected(sectionID, optionID)
    }
    public func setCoverSize(position: Double) {
        guard position.isFinite, showGridSizeOptions else { return }
        let index = Int(min(Double(LibraryCoverSize.allCases.count - 1), max(0, floor(position + 0.5))))
        let picked = LibraryCoverSize.allCases[index]
        guard picked != coverSize else { return }
        gridCellSizeDp = picked.cellSizeDp
        onGridCellSizeDpChanged(gridCellSizeDp)
    }
    public func setFadeReadItems(_ value: Bool) { fadeReadItems = value; onFadeReadItemsChanged(value) }
    public func setCoverAsPrinted(_ value: Bool) { coverAsPrinted = value; onCoverAsPrintedChanged?(value) }
    public func setViewMode(_ value: LibraryViewMode) { onViewModeChanged(value) }
    public func updateView(gridCellSizeDp: Int, fadeReadItems: Bool, coverAsPrinted: Bool) {
        self.gridCellSizeDp = gridCellSizeDp; self.fadeReadItems = fadeReadItems; self.coverAsPrinted = coverAsPrinted
    }
}
