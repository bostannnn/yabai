import CoreModel
import Observation
import SwiftUI
import YabaiUI

@MainActor @Observable public final class LibrarySearchPanelController {
    public private(set) var isOpen = false
    public private(set) var queryAtOpen = ""
    public init() {}
    public func open(currentQuery: String) { queryAtOpen = currentQuery; isOpen = true }
    public func close() { isOpen = false }
}
public enum LibrarySearchPanelSection: Hashable, Sendable { case hint, lists, tags, noMatches, books, showAll }
public let LibrarySearchPanelMaxRows = 50

/// Query changes are immediate in the current Kotlin. Suggestions run in the view's cancellable task.
@MainActor @Observable public final class LibrarySearchPanelState {
    public let controller: LibrarySearchPanelController
    public let presentation = AppSearchPanelState()
    public private(set) var query: String
    public private(set) var source: SourceType
    private(set) var preferIssueLabels: Bool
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
    private(set) var covers: LibraryFilterCovers?
    @ObservationIgnored private weak var library: LibraryScreenState?
    let onCoverVisible: LibraryCoverVisibleAction
    @ObservationIgnored public var coverURL: LibraryCoverURLProvider
    @ObservationIgnored public var onQueryChanged: (String) -> Void
    @ObservationIgnored public var onFiltersChanged: (LibraryFilterState) -> Void
    @ObservationIgnored public var onOpenItem: (ReadableItem) -> Void
    @ObservationIgnored public var onClosed: (LibrarySearchPanelOutcome) -> Void
    @ObservationIgnored private var finished = false
    @ObservationIgnored private var suggestionRevision = 0
    public init(controller: LibrarySearchPanelController = .init(), query: String, source: SourceType,
                sourceItems: [ReadableItem], results: [ReadableItem], contextTitle: String? = nil, isSeriesBrowseActive: Bool = false,
                filters: LibraryFilterState = .init(), panels: [LibraryFilterPanel] = AllLibraryFilterPanels, sorting: LibraryTagSorting = .init(),
                progress: ModelStringMap<ItemProgressSummary> = [:], localIDs: ModelStringSet = [],
                resultsReady: Bool = true, picks: Picks? = nil, lists: Lists? = nil,
                coverURL: @escaping LibraryCoverURLProvider = { item, _ in item.coverUrl },
                onCoverVisible: @escaping LibraryCoverVisibleAction = { _, _ in }, library: LibraryScreenState? = nil,
                onQueryChanged: @escaping (String) -> Void = { _ in }, onFiltersChanged: @escaping (LibraryFilterState) -> Void = { _ in },
                onOpenItem: @escaping (ReadableItem) -> Void = { _ in }, onClosed: @escaping (LibrarySearchPanelOutcome) -> Void = { _ in }) {
        self.controller = controller; self.query = query; self.source = source; self.filters = filters; self.panels = panels; self.sorting = sorting
        self.progress = progress; self.localIDs = localIDs; self.coverURL = coverURL
        self.onQueryChanged = onQueryChanged; self.onFiltersChanged = onFiltersChanged; self.onOpenItem = onOpenItem; self.onClosed = onClosed
        preferIssueLabels = isSeriesBrowseActive
        model = librarySearchPanelHostModel(sourceItems: sourceItems, visibleItems: results, isSeriesBrowseActive: isSeriesBrowseActive, query: query, contextTitle: contextTitle, source: source)
        self.picks = picks
        self.lists = lists
        self.onCoverVisible = onCoverVisible
        self.library = library
        refreshRecent(results)
        ready = resultsReady
        if !controller.isOpen { controller.open(currentQuery: query) }
    }
    private var ready = false
    private var resolvedSuggestions: Int?
    public struct Picks {
        public let contains: (String) -> Bool
        let toggle: (ReadableItem) -> Void
        public init(contains: @escaping (String) -> Bool, toggle: @escaping (ReadableItem) -> Void) {
            self.contains = contains
            self.toggle = toggle
        }
    }
    public let picks: Picks?
    /// Search opened from Lists finds the lists by name as well, before the books.
    public struct Lists {
        let find: (String) -> [FoundList]
        let open: (String) -> Void
        public init(find: @escaping (String) -> [FoundList], open: @escaping (String) -> Void) {
            self.find = find
            self.open = open
        }
    }
    public struct FoundList: Identifiable {
        public let id, name, line: String
        let cover: () -> AnyView
        public init(id: String, name: String, line: String, cover: @escaping () -> AnyView) {
            self.id = id; self.name = name; self.line = line; self.cover = cover
        }
    }
    private let lists: Lists?
    public private(set) var foundLists: [FoundList] = []
    @ObservationIgnored private var listToOpen: String?
    public var placeholder: String { lists == nil ? model.placeholder : "Search lists and \(source.displayName())" }
    var fieldPrompt: String { lists == nil ? "Title, author or tag" : "List, title, author or tag" }
    /// The lists changed while their names are searched: one arrived, was renamed or deleted.
    public func refreshLists() {
        guard !isClosing, current, searching, let lists else { return }
        foundLists = lists.find(trimmed(query))
    }
    // Like a book, an outgoing row can still receive a tap.
    package func openList(_ id: String, forQuery displayed: String) {
        guard !isClosing, current, textEquals(query, displayed), foundLists.contains(where: { textEquals($0.id, id) }) else { return }
        listToOpen = id
        leave(.Cancel)
    }
    private var current: Bool { ready && textEquals(query, resultsQuery) }
    private var recent: [ReadableItem] = []
    private(set) var resultsQuery = ""
    var displayingSearch: Bool { nonblank(resultsQuery) != nil }
    private func refreshRecent(_ visible: [ReadableItem], prepared: [ReadableItem]? = nil) {
        resultsQuery = query
        foundLists = searching ? lists?.find(trimmed(query)) ?? [] : []
        ready = true
        recent = searching ? [] : prepared ?? Self.recentBooks(visible, source: source, progress: progress)
    }
    nonisolated public static func recentBooks(_ visible: [ReadableItem], source: SourceType,
                                               progress: ModelStringMap<ItemProgressSummary>) -> [ReadableItem] {
        let dated = visible.compactMap { item -> (ReadableItem, Int64)? in
            guard item.sourceType == source, let stamp = progress[item.id]?.lastReadAtEpochMillis, stamp > 0 else { return nil }
            return (item, stamp)
        }
        return dated.sorted { $0.1 > $1.1 }.prefix(6).map { $0.0 }
    }
    public var searching: Bool { !trimmed(query).isEmpty }
    public var shown: [ReadableItem] { displayingSearch ? Array(model.results.prefix(LibrarySearchPanelMaxRows)) : recent }
    public var sections: [LibrarySearchPanelSection] {
        if !displayingSearch { return recent.isEmpty ? (searching ? [] : [.hint]) : [.books] }
        var result: [LibrarySearchPanelSection] = (foundLists.isEmpty ? [] : [.lists]) + (suggestions.isEmpty ? [] : [.tags])
        if model.results.isEmpty {
            // Avoid announcing an empty page while the phrase may still match a tag.
            if current && searching && foundLists.isEmpty && suggestions.isEmpty && (model.tagPool.isEmpty || resolvedSuggestions == revision) {
                result.append(.noMatches)
            }
        } else {
            result.append(.books)
            if current && searching && picks == nil { result.append(.showAll) }
        }
        return result
    }
    func clearNoMatches(forQuery displayed: String) {
        if textEquals(displayed, query), sections.contains(.noMatches) { setQuery("") }
    }
    public var note: String { "Titles, authors, series, tags and the words of a description" }
    var resultsHeading: String { preferIssueLabels ? librarySeriesKind(issues: model.results).plural : "Books" }
    public var showAllLabel: String {
        let all = "Show all \(libraryIntegerLabel(model.results.count, locale: .current))"
        return preferIssueLabels ? all : all + " in All books"
    }
    public func requestFocus() { if !isClosing { focusRequested = true } }
    public func setQuery(_ value: String) {
        guard !isClosing, !textEquals(query, value) else { return }
        ready = false
        query = value; revision += 1; scrollReset += 1; suggestionRevision += 1
        // The asynchronous suggestion task may not start until the next render.
        suggestions = []
        onQueryChanged(value)
    }
    // Retire outgoing rows immediately, even while the host is computing a replacement pool.
    package func beginResultsUpdate() {
        ready = false
        suggestions = []
        suggestionRevision += 1
        resolvedSuggestions = nil
    }
    public func update(sourceItems: [ReadableItem], results: [ReadableItem], contextTitle: String? = nil, isSeriesBrowseActive: Bool = false,
                       filters: LibraryFilterState, panels: [LibraryFilterPanel], sorting: LibraryTagSorting,
                       progress: ModelStringMap<ItemProgressSummary>, localIDs: ModelStringSet,
                       recentBooks: [ReadableItem]? = nil) {
        beginResultsUpdate()
        let previousPool = model.tagPool
        self.filters = filters; self.panels = panels; self.sorting = sorting; self.progress = progress; self.localIDs = localIDs
        preferIssueLabels = isSeriesBrowseActive
        model = librarySearchPanelHostModel(sourceItems: sourceItems, visibleItems: results, isSeriesBrowseActive: isSeriesBrowseActive, query: query, contextTitle: contextTitle, source: source)
        if covers != nil && previousPool != model.tagPool { covers = nil }
        refreshRecent(results, prepared: recentBooks)
        revision += 1
    }
    // Separate from the query and suggestion jobs. Neither needs to wait for the jacket index.
    func prepareCovers() async {
        guard searching, !model.tagPool.isEmpty, !isClosing else { return }
        if covers == nil {
            let ticket = revision
            let pool = model.tagPool
            let shared = library?.filterCovers
            let matches = await shared?.matches(pool) == true
            guard ticket == revision, !Task.isCancelled, !isClosing else { return }
            covers = matches ? shared : LibraryFilterCovers(pool: pool, coverImageUrlProvider: coverURL,
                                                            onCoverVisible: onCoverVisible)
        }
        await covers?.prepare()
    }
    public func resolveSuggestions() async throws {
        suggestionRevision += 1; let ticket = suggestionRevision
        guard searching, !model.tagPool.isEmpty else { suggestions = []; return }
        let next = try await Self.computeSuggestions(model.tagPool, query, sorting, panels)
        try Task.checkCancellation()
        guard ticket == suggestionRevision, !isClosing else { return }
        suggestions = next
        resolvedSuggestions = revision
    }
    @concurrent private static func computeSuggestions(
        _ items: [ReadableItem], _ query: String, _ sorting: LibraryTagSorting, _ panels: [LibraryFilterPanel]
    ) async throws -> [LibrarySearchTagSuggestion] {
        try Task.checkCancellation()
        return try librarySearchTagSuggestions(items, query, sorting, limit: 3, panels: panels)
    }
    // A row can still receive a tap while SwiftUI replaces the preceding query's results.
    func choose(_ outcome: LibrarySearchPanelOutcome, forQuery displayed: String, suggestionVersion: Int? = nil) {
        guard current, textEquals(query, displayed) else { return }
        if case .FilterByTag(let chip) = outcome {
            guard suggestionVersion == revision, resolvedSuggestions == revision,
                  chip.filterPanel != nil, suggestions.contains(where: { $0.chip == chip }) else { return }
        }
        leave(outcome)
    }
    public func leave(_ outcome: LibrarySearchPanelOutcome) {
        guard !isClosing else { return }
        if case .ShowAll = outcome, !searching || picks != nil { return }
        if case .Open(let item) = outcome, let picks {
            if current { picks.toggle(item) }
            return
        }
        self.outcome = outcome; isClosing = true; focusRequested = false; suggestionRevision += 1
        presentation.dismiss()
    }
    public func submit() {
        guard searching, current else { return }
        if let first = foundLists.first { openList(first.id, forQuery: query) } else if let first = shown.first { leave(.Open(first)) }
    }
    /// Called by the kit after dismissal; one outcome and one set of host actions.
    public func finishClosing() {
        guard !finished else { return }; finished = true
        controller.close()
        let result = librarySearchPanelHostResult(outcome: outcome, query: query, queryAtOpen: controller.queryAtOpen, filters: filters, panels: panels)
        switch outcome {
        case .ShowAll: filters = result.filters
        case .Cancel, .Open: query = result.query; onQueryChanged(result.query)
        case .FilterByTag(let chip):
            if chip.filterPanel != nil { filters = result.filters; onFiltersChanged(result.filters) }
            query = result.query; onQueryChanged(result.query)
        }
        // The host still knows this panel here, and refuses for one that was put aside.
        if let item = result.itemToOpen { onOpenItem(item) }
        if let listToOpen { lists?.open(listToOpen) }
        onClosed(outcome)
    }
}
