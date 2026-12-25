import CoreModel
import Foundation
import Observation
import YabaiUI

@MainActor public struct LibraryFilterListMode {
    public var title: String
    public var primaryLabel: String
    public var onPrimary: () -> Void
    public var onCancel: () -> Void
    public var cancelLabel: String
    public var primaryEnabled: Bool
    public var countBefore: Int?
    public var onSaveNamed: ((String) -> Void)?
    public init(title: String, primaryLabel: String, cancelLabel: String = "Cancel", primaryEnabled: Bool = true,
                countBefore: Int? = nil, onSaveNamed: ((String) -> Void)? = nil,
                onPrimary: @escaping () -> Void, onCancel: @escaping () -> Void) {
        self.title = title; self.primaryLabel = primaryLabel; self.cancelLabel = cancelLabel
        self.primaryEnabled = primaryEnabled; self.countBefore = countBefore; self.onPrimary = onPrimary; self.onCancel = onCancel
        self.onSaveNamed = onSaveNamed
    }
}
public struct LibraryFilterSheetSavedState: Codable, Equatable, Sendable {
    public var pages: [String] = []
    public var pageLetter: String?
    public var findQuery = ""
    public var facetQuery = ""
    public var overviewSection: String?
    public var exactPages = false
    public init() {}
}

@MainActor @Observable public final class LibraryFilterSheetState {
    @ObservationIgnored private var offered = LibraryFilterOffered()
    @ObservationIgnored private var languages: LibraryFilterLanguages
    public private(set) var sections: [LibraryFilterPanel] = []
    private func rememberSections() {
        let current = withChoice
        sections = panels.filter { sections.contains($0) || current.contains($0) }
    }
    public private(set) var panels: [LibraryFilterPanel]
    public private(set) var filters: LibraryFilterState
    public private(set) var facets: LibraryFilterFacets
    public private(set) var libraryTitlesById: ModelStringMap<String>
    public private(set) var shownCount: Int
    public private(set) var totalCount: Int?
    public var saved: LibraryFilterSheetSavedState
    public var listMode: LibraryFilterListMode?
    public private(set) var tagSheet: LibraryTagSortSheetState?
    public let source: SourceType?
    @ObservationIgnored private var tagContext = LibraryTagSortingContext.Empty
    private var tagEntries: [LibraryTagEntry] = []
    public private(set) var isPresented = true
    public private(set) var navigationRevision = 0
    public let pagesState: LibraryPagesFilterState
    @ObservationIgnored public var onFilterStateChanged: (LibraryFilterState) -> Void
    @ObservationIgnored public var onClearFilters: () -> Void
    @ObservationIgnored public var onDismiss: () -> Void
    @ObservationIgnored public var onSaveAsList: (() -> Void)?
    @ObservationIgnored private var lastOpenRequest: Int?
    public init(panels: [LibraryFilterPanel], filters: LibraryFilterState = .init(), facets: LibraryFilterFacets = .init(),
                libraryTitlesById: ModelStringMap<String> = [:], shownCount: Int, totalCount: Int? = nil,
                source: SourceType? = nil, initialPanel: LibraryFilterPanel? = nil, saved: LibraryFilterSheetSavedState? = nil,
                listMode: LibraryFilterListMode? = nil, onFilterStateChanged: @escaping (LibraryFilterState) -> Void = { _ in },
                onClearFilters: @escaping () -> Void = {}, onDismiss: @escaping () -> Void = {}, onSaveAsList: (() -> Void)? = nil) {
        var initial = LibraryFilterOffered()
        let display = LibraryFilterLanguages(initial.steady(facets), filters)
        self.offered = initial
        self.languages = display
        self.panels = panels; self.filters = display.state; self.facets = display.facets; self.libraryTitlesById = libraryTitlesById
        self.source = source
        self.shownCount = shownCount; self.totalCount = totalCount; self.saved = saved ?? .init(); self.listMode = listMode
        self.onFilterStateChanged = onFilterStateChanged; self.onClearFilters = onClearFilters; self.onDismiss = onDismiss; self.onSaveAsList = onSaveAsList
        pagesState = .init(range: filters.pages, histogram: facets.pages)
        pagesState.onRangeChanged = { [weak self] range in guard let self else { return }; self.apply(self.filters.copy { $0.pages = range }) }
        rememberSections()
        if saved == nil {
            open(at: initialPanel)
            if page == nil && libraryLengthBuckets(range: filters.pages) == nil { showExactPages() }
        }
    }
    public func updateTagContext(_ context: LibraryTagSortingContext) {
        tagContext = context
        // Every rendered value checks eligibility; build the source inventory once per host update.
        tagEntries = source.map { source in
            libraryTagEntries(context.items.filter { $0.sourceType == source }, context.sortingFor(source: source) ?? .init())
        } ?? []
        if let sheet = tagSheet { sheet.updateSorting(context.sortingFor(source: sheet.target.source) ?? .init()) }
    }
    func tagSortAction(_ panel: LibraryFilterPanel, value: String) -> (() -> Void)? {
        guard tagSortTarget(panel, value: value) != nil else { return nil }
        return { self.openTagSort(panel, value: value) }
    }
    public func openTagSort(_ panel: LibraryFilterPanel, value: String) {
        guard let target = tagSortTarget(panel, value: value) else { return }
        tagSheet = .init(target: target,
            sorting: tagContext.sortingFor(source: target.source) ?? .init(),
            onSort: { [weak self] source, changes in self?.tagContext.onSort(source, changes) },
            onFilterByTag: { [weak self] chip in
                guard let self, let panel = chip.filterPanel, panels.contains(panel) else { return }
                apply(filters.filteringBy(chip))
            }, onDismiss: { [weak self] in self?.tagSheet = nil })
    }
    private func tagSortTarget(_ panel: LibraryFilterPanel, value: String) -> LibraryTagSortTarget? {
        guard let source, [.SetIn, .When, .Tag].contains(panel) else { return nil }
        let eligible = tagEntries.filter { panel == .SetIn || $0.field == .TAG }
        // A real value keeps its own action, even when it also names a country or pile.
        // Keep Locations' existing precedence when both fields carry that exact name.
        let direct = eligible.filter { textEquals(libraryTagKey($0.name), libraryTagKey(value)) }
        let entry: LibraryTagEntry?
        if let exact = direct.first(where: { $0.field == .LOCATION }) ?? direct.first {
            entry = exact
        } else {
            let underlying = eligible.filter {
                switch panel {
                case .SetIn:
                    $0.shownAs.kind == .PLACE && libraryPlaceCountry($0.name).map { textEquals($0, value) } == true
                case .When:
                    $0.shownAs.kind == .ERA && libraryEraSlot($0.name).map { textEquals($0.label, value) } == true
                default: false
                }
            }
            entry = underlying.count == 1 ? underlying.first : nil
        }
        return entry.map { .init(source: source, field: $0.field, name: $0.name) }
    }
    public var page: LibraryFilterPanel? { saved.pages.last.flatMap(LibraryFilterPanel.init(rawValue:)) }
    public var title: String { page == .Pages ? "Page range" : page?.label ?? listMode?.title ?? "Filters" }
    public var subtitle: String? {
        guard page == nil else { return nil }
        if let before = listMode?.countBefore { return "\(appCount(Int32(clamping: shownCount))) match now · \(appCount(Int32(clamping: before))) before" }
        return libraryFilterShowingLabel(shownCount: shownCount, totalCount: totalCount)
    }
    public var showLabel: String { libraryFilterShowButtonLabel(shownCount: shownCount) }
    public var anyApplied: Bool { panels.contains { $0.selectedCount(filterState: filters) > 0 } }
    var withChoice: [LibraryFilterPanel] {
        panels.filter { panel in
            let available = [.ReadingStatus, .Format, .Location].contains(panel)
                ? !libraryFilterChipOptions(panel: panel, state: filters, facets: facets).isEmpty
                : panel.isEnabled(filterState: filters, filterFacets: facets, libraryTitlesById: libraryTitlesById)
            return available && panel.offersChoice(filterState: filters, filterFacets: facets)
        }
    }
    var groupHeadings: ModelOrderedMap<Int, String> { libraryFilterGroupHeadings(sections: sections) }
    var findGroups: [LibraryFilterFindGroup] {
        // Fixed nonnegative limit, so the model's invalid-limit error cannot occur.
        (try? libraryFilterFindGroups(query: saved.findQuery, panels: panels, state: filters, facets: facets, libraryTitlesById: libraryTitlesById)) ?? []
    }
    var facetGroups: [LibraryFacetPageGroup] {
        guard let page else { return [] }
        return libraryFacetPageGroups(panel: page, state: filters, facets: facets, libraryTitlesById: libraryTitlesById, query: saved.facetQuery)
    }
    public var letterScrollIndex: Int? { saved.pageLetter.flatMap { libraryFacetPageLetterIndex(facetGroups, $0) } }
    public var facetSearchPlaceholder: String {
        guard let page else { return "" }
        return "Search \(libraryFacetValueCount(panel: page, state: filters, facets: facets)) \(page.pluralLabel)"
    }
    // On the phone the range belongs to its page, never to the overview after Back.
    public var showsExactPages: Bool { page == .Pages }
    public func setFindQuery(_ value: String) { saved.findQuery = value }
    public func setFacetQuery(_ value: String) { saved.facetQuery = value }
    public func open(at panel: LibraryFilterPanel?, request: Int? = nil) {
        if let request, lastOpenRequest == request { return }
        lastOpenRequest = request
        saved.pages = []; saved.pageLetter = nil; saved.facetQuery = ""; saved.exactPages = false
        saved.overviewSection = panel.flatMap { panels.contains($0) ? $0.rawValue : nil }
        if let panel, panels.contains(panel), panel.opensAsPage { saved.pages = [panel.rawValue] }
        if panel == .Pages, panels.contains(.Pages) { saved.exactPages = true; saved.pages = [LibraryFilterPanel.Pages.rawValue] }
        navigationRevision += 1
    }
    public func push(_ panel: LibraryFilterPanel, letter: String? = nil) {
        guard panels.contains(panel) else { return }
        saved.pages.append(panel.rawValue); saved.pageLetter = letter; saved.facetQuery = ""; navigationRevision += 1
    }
    public func back() {
        if !saved.pages.isEmpty { saved.pages.removeLast() }
        saved.exactPages = page == .Pages
        saved.pageLetter = nil; saved.facetQuery = ""; navigationRevision += 1
    }
    public func showExactPages() { saved.exactPages = true; push(.Pages) }
    public func toggle(_ panel: LibraryFilterPanel, value: String) { apply(filters.toggling(panel: panel, value: value)) }
    public func apply(_ value: LibraryFilterState) {
        filters = value; pagesState.update(range: value.pages, histogram: facets.pages); rememberSections()
        onFilterStateChanged(languages.restore(value))
    }
    public func clearAll() { filters = .init(); _ = languages.restore(filters); pagesState.update(range: nil, histogram: facets.pages); onClearFilters() }
    public func clearPage() {
        if let page { apply(filters.visibleInPanels(LibraryFilterPanel.allCases.filter { $0 != page })) }
    }
    public func dismiss() { guard isPresented else { return }; isPresented = false; onDismiss() }
    public func showBooks() { dismiss() }
    public func saveAsList() { guard let onSaveAsList else { return }; onSaveAsList(); dismiss() }
    public func update(panels: [LibraryFilterPanel], filters: LibraryFilterState, facets: LibraryFilterFacets,
                       libraryTitlesById: ModelStringMap<String>, shownCount: Int, totalCount: Int?) {
        let previousRange = self.filters.pages
        if self.panels != panels || self.libraryTitlesById != libraryTitlesById || self.totalCount != totalCount {
            offered = .init()
            sections = []
        }
        languages = LibraryFilterLanguages(offered.steady(facets), filters)
        self.panels = panels; self.filters = languages.state; self.facets = languages.facets; self.libraryTitlesById = libraryTitlesById
        self.shownCount = shownCount; self.totalCount = totalCount
        rememberSections()
        pagesState.update(range: filters.pages, histogram: facets.pages)
        if previousRange != filters.pages && page == nil && libraryLengthBuckets(range: filters.pages) == nil { showExactPages() }
    }
}
