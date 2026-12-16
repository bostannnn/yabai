import CoreModel
import Foundation
import Observation

public struct LibraryTagsSettingsSavedState: Codable, Equatable, Sendable {
    public var tabName = LibraryTagKind.PLACE.rawValue
    public var query = ""
    /// A fold is keyed by its group and count, just as rememberSaveable(entries.size).
    public var unfoldedGroups: [String: Int] = [:]
    public init() {}
}
private struct LibraryTagWrite: Sendable { let source: SourceType; let changes: [LibraryTagSortChange] }
@MainActor @Observable public final class LibraryTagsSettingsState {
    public private(set) var source: SourceType
    public var sourceOrder: [SourceType]
    public private(set) var items: [ReadableItem]
    public private(set) var sortingBySource: ModelOrderedMap<SourceType, LibraryTagSorting>?
    public var saved: LibraryTagsSettingsSavedState
    public private(set) var tagSheet: LibraryTagSortSheetState?
    public private(set) var errorMessage: String?
    private(set) var model: LibraryTagsPageModel?
    @ObservationIgnored public var onSourceChanged: (SourceType) -> Void
    @ObservationIgnored public var onSort: (SourceType, [LibraryTagSortChange]) -> Void
    @ObservationIgnored private let store: (any LibraryTagChoiceStore)?
    @ObservationIgnored private let writes: AsyncStream<LibraryTagWrite>
    @ObservationIgnored private let continuation: AsyncStream<LibraryTagWrite>.Continuation
    private var revision = 0
    public init(source: SourceType, sourceOrder: [SourceType] = [], items: [ReadableItem],
                sortingBySource: ModelOrderedMap<SourceType, LibraryTagSorting>? = nil, saved: LibraryTagsSettingsSavedState = .init(),
                store: (any LibraryTagChoiceStore)? = nil, onSourceChanged: @escaping (SourceType) -> Void = { _ in },
                onSort: @escaping (SourceType, [LibraryTagSortChange]) -> Void = { _, _ in }) {
        self.source = source; self.sourceOrder = sourceOrder; self.items = items; self.sortingBySource = sortingBySource; self.saved = saved
        self.store = store; self.onSourceChanged = onSourceChanged; self.onSort = onSort
        let stream = AsyncStream<LibraryTagWrite>.makeStream(); writes = stream.stream; continuation = stream.continuation
    }
    deinit { continuation.finish() }
    public var sources: [SourceType] { SourceType.allCases.inRailOrder(sourceOrder) }
    public var tab: LibraryTagKind { LibraryTagKind(rawValue: saved.tabName) ?? .PLACE }
    public var sortedEntries: [LibraryTagEntry] { model?.sorted ?? [] }
    public var newEntries: [LibraryTagEntry] { model?.new ?? [] }
    public var reviewsGuesses: Bool { model?.reviewsGuesses == true }
    public var shownSorted: [LibraryTagEntry] {
        sortedEntries.filter { $0.shownAs.kind == tab && (trimmed(saved.query).isEmpty || libraryCaseInsensitiveIndex($0.name, trimmed(saved.query)) != nil) }
    }
    var guessPlaces: [(LibraryPlaceRegion, [LibraryTagEntry])] { libraryTagsByRegion(entries: newEntries, placement: \.proposed) }
    var guessTimes: ([LibraryTagEntry], [LibraryTagEntry]) { libraryTagsByTime(entries: newEntries.filter { $0.proposed.kind == .ERA }) }
    var guessAbout: [LibraryTagEntry] { newEntries.filter { $0.proposed.kind == .THEME } }
    var sortedPlaces: [(LibraryPlaceRegion, [LibraryTagEntry])] { libraryTagsByRegion(entries: shownSorted, placement: \.shownAs) }
    var sortedTimes: ([LibraryTagEntry], [LibraryTagEntry]) { libraryTagsByTime(entries: shownSorted) }
    func sortedCount(_ kind: LibraryTagKind) -> Int { sortedEntries.filter { $0.shownAs.kind == kind }.count }
    public var emptyLabel: String { "No \(source.displayName()) book has tags yet. Filters puts each tag in Set in, When or About once you sort it here." }
    public func selectSource(_ value: SourceType) {
        // Retire stale rows before actions can write to the newly selected source.
        if value != source { model = nil }
        source = value; revision += 1; onSourceChanged(value)
    }
    public func selectTab(_ value: LibraryTagKind) { saved.tabName = value.rawValue }
    public func setQuery(_ value: String) { saved.query = value }
    public func setItems(_ value: [ReadableItem]) { items = value; revision += 1 }
    public func updateSortings(_ value: ModelOrderedMap<SourceType, LibraryTagSorting>?) {
        sortingBySource = value; revision += 1
        if let sheet = tagSheet { sheet.updateSorting(value?[sheet.target.source] ?? .init()) }
    }
    var taskRevision: Int { revision }
    public func recompute() async throws {
        let ticket = revision
        guard let sortings = sortingBySource else { model = nil; return }
        let next = await Self.compute(items, source, sortings[source] ?? .init())
        try Task.checkCancellation()
        if ticket == revision { model = next }
    }
    @concurrent private static func compute(_ items: [ReadableItem], _ source: SourceType, _ sorting: LibraryTagSorting) async -> LibraryTagsPageModel {
        libraryTagsPageModel(items: items, source: source, sorting: sorting)
    }
    public func open(_ entry: LibraryTagEntry) {
        tagSheet = .init(target: .init(source: source, field: entry.field, name: entry.name), sorting: sortingBySource?[source] ?? .init(),
                         onSort: { [weak self] source, changes in self?.requestSort(source, changes) }, onDismiss: { [weak self] in self?.tagSheet = nil })
    }
    public func accept(_ entry: LibraryTagEntry) {
        if entry.guess == nil && entry.field == .LOCATION { open(entry) }
        else { requestSort(source, [entry.acceptChange()]) }
    }
    public func acceptAll() { requestSort(source, newEntries.map { $0.acceptChange() }) }
    private func requestSort(_ source: SourceType, _ changes: [LibraryTagSortChange]) {
        if store != nil { continuation.yield(.init(source: source, changes: changes)) }
        else { onSort(source, changes) }
    }
    /// Both collectors belong to the view lifetime, with writes serialized in input order.
    public func observeStore() async throws {
        guard let store else { return }
        for try await value in store.sortings {
            try Task.checkCancellation(); updateSortings(value); try await recompute()
        }
    }
    public func persistChoices() async throws {
        guard let store else { return }
        for await write in writes {
            try Task.checkCancellation()
            do { try await store.sort(source: write.source, changes: write.changes); errorMessage = nil }
            catch { try Task.checkCancellation(); if error is CancellationError { throw error }; errorMessage = error.localizedDescription }
        }
    }
    public func shownChips(_ entries: [LibraryTagEntry], group: String, limit: Int) -> [LibraryTagEntry] {
        saved.unfoldedGroups[group] == entries.count ? entries : Array(entries.prefix(limit))
    }
    public func unfold(group: String, count: Int) { saved.unfoldedGroups[group] = count }
}
