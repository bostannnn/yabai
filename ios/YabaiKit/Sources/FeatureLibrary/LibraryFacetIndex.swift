import CoreModel
import Foundation
import YabaiUI

struct LibraryFacetRequest: Equatable, Sendable {
    let revision: UUID
    let page: LibraryFilterPanel?
    let query: [UInt16]
}

struct LibraryFacetResult: Sendable {
    let request: LibraryFacetRequest
    var rows: LibraryFacetRows?
    var found: [LibraryFilterFindGroup] = []
    var counts: [LibraryFilterPanel: Int] = [:]
}

/// Retain the alphabetic order across picks. Find has a different order because
/// its rank includes the contextual counts and currently selected values.
actor LibraryFacetIndex {
    private var orders: [LibraryFilterPanel: LibraryFacetOrder] = [:]
    private var findRevision: UUID?
    private var findOrders: [LibraryFilterPanel: LibraryFindOrder] = [:]
    private var blank: LibraryFacetResult?
    private var overview: LibraryFacetResult?

    func resolve(_ request: LibraryFacetRequest, panels: [LibraryFilterPanel], state: LibraryFilterState,
                 facets: LibraryFilterFacets, titles: ModelStringMap<String>) throws -> LibraryFacetResult {
        try Task.checkCancellation()
        if let blank, blank.request == request { return blank }
        if let overview, overview.request == request { return overview }
        var result = LibraryFacetResult(request: request)
        let query = trimmed(String(decoding: request.query, as: UTF16.self))
        if let panel = request.page {
            let values = facets.values(panel: panel)
            let selected = state.selectedValues(panel: panel)
            let order: LibraryFacetOrder
            if let cached = orders[panel], cached.matches(values, selected, titles) {
                order = cached
            } else {
                order = LibraryFacetOrder(panel: panel, values: values, selected: selected, titles: titles)
                orders[panel] = order
            }
            let data = try order.groups(state, facets, query: query)
            try Task.checkCancellation()
            let count = panel == .Library ? libraryFacetValueCount(panel: panel, state: state, facets: facets) : order.sorted.count
            result.rows = .init(groups: data.groups, letters: data.letters, lettered: count > AppLetterStripDefaults.minimumCount)
            if query.isEmpty { blank = result }
        } else if !query.isEmpty {
            if findRevision != request.revision {
                findRevision = request.revision
                findOrders = [:]
            }
            for panel in panels where panel.opensAsPage {
                try Task.checkCancellation()
                let order = findOrders[panel] ?? LibraryFindOrder(panel, state, facets, titles)
                findOrders[panel] = order
                if let group = try order.matches(query) { result.found.append(group) }
            }
        } else {
            for panel in panels where panel.opensAsPage {
                try Task.checkCancellation()
                result.counts[panel] = libraryFacetValueCount(panel: panel, state: state, facets: facets)
            }
            overview = result
        }
        return result
    }
}

extension LibraryFilterSheetState {
    var facetRequest: LibraryFacetRequest {
        .init(revision: facetRevision, page: page, query: textKey(page == nil ? saved.findQuery : saved.facetQuery))
    }

    func prepareFacets() async {
        let request = facetRequest
        guard request.page != .Pages, request != prepared?.request else { return }
        // Unfiltered places and periods have dedicated layouts, with no alphabetic list.
        if (page == .SetIn || page == .When) && trimmed(saved.facetQuery).isEmpty { return }
        let result = try? await facetIndex.resolve(request, panels: panels, state: filters, facets: facets, titles: libraryTitlesById)
        guard !Task.isCancelled, facetRequest == request, let result else { return }
        prepared = result
    }
}
