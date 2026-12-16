import CoreModel
import Observation
import YabaiUI

@MainActor @Observable public final class LibrarySearchPanelController {
    public private(set) var isOpen = false
    public private(set) var queryAtOpen = ""
    public init() {}
    public func open(currentQuery: String) { queryAtOpen = currentQuery; isOpen = true }
    public func close() { isOpen = false }
}
public enum LibrarySearchPanelSection: Hashable, Sendable { case hint, tags, noMatches, books, showAll }
public let LibrarySearchPanelMaxRows = 50

/// Query changes are immediate in the current Kotlin. Suggestions run in the view's cancellable task.
@MainActor @Observable public final class LibrarySearchPanelState {
    public let controller: LibrarySearchPanelController
    public let presentation = AppSearchPanelState()
    public private(set) var query: String
    public private(set) var source: SourceType
    public private(set) var model: LibrarySearchPanelHostModel
    public private(set) var filters: LibraryFilterState
    public private(set) var panels: [LibraryFilterPanel]
    public private(set) var suggestions: [LibrarySearchTagSuggestion] = []
    public private(set) var progress: ModelStringMap<ItemProgressSummary>
    public private(set) var localIDs: ModelStringSet
    public private(set) var sorting: LibraryTagSorting
    public private(set) var revision = 0
    public private(set) var scrollReset = 0
    public private(set) var focusRequested = false
    public private(set) var outcome: LibrarySearchPanelOutcome = .Cancel
    public private(set) var isClosing = false
    @ObservationIgnored public var coverURL: LibraryCoverURLProvider
    @ObservationIgnored public var onQueryChanged: (String) -> Void
    @ObservationIgnored public var onFiltersChanged: (LibraryFilterState) -> Void
    @ObservationIgnored public var onOpenItem: (ReadableItem) -> Void
    @ObservationIgnored public var onClosed: (LibrarySearchPanelOutcome) -> Void
    @ObservationIgnored private var finished = false
    @ObservationIgnored private var suggestionRevision = 0
    public init(controller: LibrarySearchPanelController = .init(), query: String, source: SourceType,
                sourceItems: [ReadableItem], results: [ReadableItem], contextTitle: String? = nil, isSeriesBrowseActive: Bool = false,
                filters: LibraryFilterState = .init(), panels: [LibraryFilterPanel] = [], sorting: LibraryTagSorting = .init(),
                progress: ModelStringMap<ItemProgressSummary> = [:], localIDs: ModelStringSet = [],
                coverURL: @escaping LibraryCoverURLProvider = { item, _ in item.coverUrl },
                onQueryChanged: @escaping (String) -> Void = { _ in }, onFiltersChanged: @escaping (LibraryFilterState) -> Void = { _ in },
                onOpenItem: @escaping (ReadableItem) -> Void = { _ in }, onClosed: @escaping (LibrarySearchPanelOutcome) -> Void = { _ in }) {
        self.controller = controller; self.query = query; self.source = source; self.filters = filters; self.panels = panels; self.sorting = sorting
        self.progress = progress; self.localIDs = localIDs; self.coverURL = coverURL
        self.onQueryChanged = onQueryChanged; self.onFiltersChanged = onFiltersChanged; self.onOpenItem = onOpenItem; self.onClosed = onClosed
        model = librarySearchPanelHostModel(sourceItems: sourceItems, visibleItems: results, isSeriesBrowseActive: isSeriesBrowseActive, query: query, contextTitle: contextTitle, source: source)
        refreshRecent(results)
        if !controller.isOpen { controller.open(currentQuery: query) }
    }
    private var visibleCount = 0
    private var recent: [ReadableItem] = []
    private func refreshRecent(_ visible: [ReadableItem]) {
        visibleCount = visible.count
        guard !searching else { recent = []; return }
        let dated = visible.compactMap { item -> (ReadableItem, Int64)? in
            guard item.sourceType == source, let stamp = progress[item.id]?.lastReadAtEpochMillis, stamp > 0 else { return nil }
            return (item, stamp)
        }
        recent = dated.sorted { $0.1 > $1.1 }.prefix(6).map { $0.0 }
    }
    public var searching: Bool { !trimmed(query).isEmpty }
    public var shown: [ReadableItem] { searching ? Array(model.results.prefix(LibrarySearchPanelMaxRows)) : recent }
    public var sections: [LibrarySearchPanelSection] {
        if !searching {
            guard visibleCount > 0 else { return [.hint] }
            return recent.isEmpty ? [.hint, .showAll] : [.books, .showAll]
        }
        return (suggestions.isEmpty ? [] : [.tags]) + (model.results.isEmpty ? [.noMatches] : [.books, .showAll])
    }
    public var note: String { searching ? "No books match “\(trimmed(query))”" : "Titles, authors, series, tags and the words of a description" }
    public var showAllLabel: String { "Show all \(appCount(Int32(clamping: visibleCount))) in All books" }
    public func requestFocus() { if !isClosing { focusRequested = true } }
    public func setQuery(_ value: String) {
        guard !isClosing, !textEquals(query, value) else { return }
        query = value; revision += 1; scrollReset += 1; suggestionRevision += 1
        // The asynchronous suggestion task may not start until the next render.
        suggestions = []
        onQueryChanged(value)
    }
    public func update(sourceItems: [ReadableItem], results: [ReadableItem], contextTitle: String? = nil, isSeriesBrowseActive: Bool = false,
                       filters: LibraryFilterState, panels: [LibraryFilterPanel], sorting: LibraryTagSorting,
                       progress: ModelStringMap<ItemProgressSummary>, localIDs: ModelStringSet) {
        self.filters = filters; self.panels = panels; self.sorting = sorting; self.progress = progress; self.localIDs = localIDs
        model = librarySearchPanelHostModel(sourceItems: sourceItems, visibleItems: results, isSeriesBrowseActive: isSeriesBrowseActive, query: query, contextTitle: contextTitle, source: source)
        refreshRecent(results)
        revision += 1; suggestionRevision += 1
    }
    public func resolveSuggestions() async throws {
        suggestionRevision += 1; let ticket = suggestionRevision
        guard searching, !model.tagPool.isEmpty else { suggestions = []; return }
        let next = try await Self.computeSuggestions(model.tagPool, query, sorting)
        try Task.checkCancellation()
        guard ticket == suggestionRevision, !isClosing else { return }
        suggestions = next
    }
    @concurrent private static func computeSuggestions(_ items: [ReadableItem], _ query: String, _ sorting: LibraryTagSorting) async throws -> [LibrarySearchTagSuggestion] {
        try Task.checkCancellation(); return try librarySearchTagSuggestions(items, query, sorting)
    }
    // A row can still receive a tap while SwiftUI replaces the preceding query's results.
    func choose(_ outcome: LibrarySearchPanelOutcome, forQuery displayed: String) {
        guard textEquals(query, displayed) else { return }
        leave(outcome)
    }
    public func leave(_ outcome: LibrarySearchPanelOutcome) {
        guard !isClosing else { return }
        self.outcome = outcome; isClosing = true; focusRequested = false; suggestionRevision += 1
        presentation.dismiss()
    }
    public func submit() { if searching, let first = shown.first { leave(.Open(first)) } }
    /// Called by the kit after dismissal; one outcome and one set of host actions.
    public func finishClosing() {
        guard !finished else { return }; finished = true
        controller.close()
        let result = librarySearchPanelHostResult(outcome: outcome, query: query, queryAtOpen: controller.queryAtOpen, filters: filters, panels: panels)
        switch outcome {
        case .ShowAll: break
        case .Cancel, .Open: query = result.query; onQueryChanged(result.query)
        case .FilterByTag(let chip):
            if chip.filterPanel.map(panels.contains) == true { filters = result.filters; onFiltersChanged(result.filters) }
            query = result.query; onQueryChanged(result.query)
        }
        if let item = result.itemToOpen { onOpenItem(item) }
        onClosed(outcome)
    }
}
