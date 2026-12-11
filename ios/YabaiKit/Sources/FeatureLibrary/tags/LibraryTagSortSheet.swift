import CoreModel
import Observation

public struct LibraryTagSortTarget: Hashable, Sendable {
    public var source: SourceType
    public var field: LibraryTagField
    public var name: String
    public init(source: SourceType, field: LibraryTagField, name: String) { self.source = source; self.field = field; self.name = name }
    public static func == (a: Self, b: Self) -> Bool { a.source == b.source && a.field == b.field && textEquals(a.name, b.name) }
    public func hash(into h: inout Hasher) { h.combine(source); h.combine(field); h.combine(textKey(name)) }
}
public extension LibraryTagKind {
    var browseRow: LibraryBrowseRow {
        switch self { case .PLACE: .SET_IN; case .ERA: .WHEN; case .THEME: .ABOUT }
    }
}
func libraryTagUnsorted(_ field: LibraryTagField) -> LibraryTagChoice {
    field == .TAG ? .init(kind: .THEME) : .init(kind: .PLACE, region: .ELSEWHERE)
}
func libraryTagSortGuess(_ target: LibraryTagSortTarget) -> LibraryTagChoice? {
    target.field == .TAG ? libraryTagGuess(target.name) : libraryPlaceRegionGuess(target.name).map { .init(kind: .PLACE, region: $0) }
}
func libraryTagSheetSubtitle(_ target: LibraryTagSortTarget, books: Int, isNew: Bool) -> String {
    let what = target.field == .TAG ? (isNew ? "New tag · " : "") : (isNew ? "New location · " : "Location · ")
    return "\(what)\(bookCountLabel(count: books)) · \(target.source.displayName())"
}
func libraryTagSheetExplanation(_ target: LibraryTagSortTarget, guess: LibraryTagChoice?, isNew: Bool) -> String {
    if target.field == .LOCATION {
        let why = guess?.region.map { "The app guessed \($0.label)." } ?? "The app doesn't know the name, so it is in Elsewhere until you pick a region."
        return "\(target.source.displayName()) lists this as a location, so it is a place. \(why)"
    }
    let why: String
    switch guess?.kind {
    case .PLACE: why = "The app guessed Set in · \((guess?.region ?? .ELSEWHERE).label), because \(target.name) is on its list of place names."
    case .ERA: why = "The app guessed When, because \(target.name) reads as a date or a period."
    default: why = "The app has no guess for this tag."
    }
    return why + " " + (isNew ? "It is in About until you choose." : "Your choice holds for every book with this tag.")
}
func libraryTagBooks(_ items: [ReadableItem], _ target: LibraryTagSortTarget) -> [ReadableItem] {
    let key = libraryTagKey(target.name)
    return items.filter { item in
        guard item.sourceType == target.source else { return false }
        let facets = item.facetMetadata()
        return (target.field == .TAG ? facets.tags : facets.locations).contains { textEquals(libraryTagKey($0), key) }
    }
}
func libraryTagBookLine(_ book: ReadableItem, _ target: LibraryTagSortTarget) -> String {
    let others = book.facetMetadata().tags.filter { !textEquals(libraryTagKey($0), libraryTagKey(target.name)) }.prefix(2)
    return ([book.librarySecondaryText()].compactMap { $0 } + others).joined(separator: " · ")
}

@MainActor @Observable public final class LibraryTagSortSheetState {
    public let target: LibraryTagSortTarget
    public private(set) var books: [ReadableItem] = []
    public private(set) var sorting: LibraryTagSorting
    public private(set) var isPresented = true
    @ObservationIgnored public var onSort: (SourceType, [LibraryTagSortChange]) -> Void
    @ObservationIgnored public var onFilterByTag: ((LibraryBrowseChip) -> Void)?
    @ObservationIgnored public var onDismiss: () -> Void
    @ObservationIgnored private var revision = 0
    public init(target: LibraryTagSortTarget, sorting: LibraryTagSorting = .init(),
                onSort: @escaping (SourceType, [LibraryTagSortChange]) -> Void, onFilterByTag: ((LibraryBrowseChip) -> Void)? = nil,
                onDismiss: @escaping () -> Void = {}) {
        self.target = target; self.sorting = sorting; self.onSort = onSort; self.onFilterByTag = onFilterByTag; self.onDismiss = onDismiss
    }
    public var choice: LibraryTagChoice? { sorting.choiceOf(target.field, target.name) }
    public var guess: LibraryTagChoice? { libraryTagSortGuess(target) }
    public var shown: LibraryTagChoice { choice ?? libraryTagUnsorted(target.field) }
    public var subtitle: String { libraryTagSheetSubtitle(target, books: books.count, isNew: choice == nil) }
    public var explanation: String { libraryTagSheetExplanation(target, guess: guess, isNew: choice == nil) }
    public var shownBooks: [ReadableItem] { Array(books.prefix(5)) }
    public func updateSorting(_ value: LibraryTagSorting) { sorting = value }
    public func loadBooks(_ items: [ReadableItem]) async throws {
        revision += 1; let ticket = revision
        let next = await Self.compute(items, target)
        try Task.checkCancellation()
        if ticket == revision { books = next }
    }
    @concurrent private static func compute(_ items: [ReadableItem], _ target: LibraryTagSortTarget) async -> [ReadableItem] { libraryTagBooks(items, target) }
    public func selectKind(_ kind: LibraryTagKind) {
        guard target.field == .TAG else { return }
        let region = kind == .PLACE ? shown.region ?? guess?.region : nil
        save(.init(kind: kind, region: region))
    }
    public func selectRegion(_ region: LibraryPlaceRegion) { save(.init(kind: .PLACE, region: region)) }
    private func save(_ choice: LibraryTagChoice) { onSort(target.source, [.init(field: target.field, name: target.name, choice: choice)]) }
    public func filterByIt() {
        guard !books.isEmpty, let onFilterByTag else { return }
        onFilterByTag(.init(row: shown.kind.browseRow, value: target.name)); dismiss()
    }
    public func dismiss() { guard isPresented else { return }; isPresented = false; onDismiss() }
}
