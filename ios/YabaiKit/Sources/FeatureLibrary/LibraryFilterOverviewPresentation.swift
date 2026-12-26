import CoreModel
import YabaiUI

/// Presentation values are all obtained from the already ported models, never counted by views.
extension LibraryFilterSheetState {
    func options(_ panel: LibraryFilterPanel, limit: Int = OpenValueLimit) -> [LibraryFilterChipOption] {
        (try? libraryFilterSectionOptions(panel: panel, state: filters, facets: facets, libraryTitlesById: libraryTitlesById, limit: limit)) ?? []
    }
    func valueCount(_ panel: LibraryFilterPanel) -> Int {
        if let result = prepared, result.request == facetRequest, let count = result.counts[panel] { return count }
        return libraryFacetValueCount(panel: panel, state: filters, facets: facets)
    }
    func places(limit: Int = OpenValueLimit) -> [LibraryFilterPlaceRow] { (try? libraryFilterPlaceRows(state: filters, facets: facets, limit: limit)) ?? [] }
    var timeline: [AppTimelineEntry] { libraryFilterTimelineRows(state: filters, facets: facets).map { .init(key: $0.value, label: $0.value, count: $0.count.map { Int32(clamping: $0) }, selected: $0.selected, period: $0.period) } }
    var lengths: [LibraryFilterChipOption] {
        let picked = libraryLengthBuckets(range: filters.pages)
        return LibraryLengthBucket.allCases.map { bucket in
            .init(key: bucket.label, label: bucket.label, count: try? bucket.count(histogram: facets.pages),
                  selected: picked?.contains(bucket) == true, toggled: filters.copy {
                      $0.pages = libraryLengthRangeToggling(range: $0.pages, bucket: bucket)
                  })
        }
    }
}
