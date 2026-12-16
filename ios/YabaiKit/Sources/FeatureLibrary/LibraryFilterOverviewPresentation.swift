import CoreModel
import YabaiUI

/// Presentation values are all obtained from the already ported models, never counted by views.
extension LibraryFilterSheetState {
    func options(_ panel: LibraryFilterPanel, limit: Int) -> [LibraryFilterChipOption] {
        (try? libraryFilterSectionOptions(panel: panel, state: filters, facets: facets, libraryTitlesById: libraryTitlesById, limit: limit)) ?? []
    }
    func tiles(_ panel: LibraryFilterPanel) -> LibraryFilterTiles {
        (try? libraryFilterTiles(panel: panel, state: filters, facets: facets, libraryTitlesById: libraryTitlesById, maxTiles: AppTileGridDefaults.maxTiles)) ?? .init(tiles: [], moreCount: 0, moreNames: [])
    }
    func valueCount(_ panel: LibraryFilterPanel) -> Int { libraryFacetValueCount(panel: panel, state: filters, facets: facets) }
    func allLabel(_ panel: LibraryFilterPanel) -> String { "All \(appCount(Int32(clamping: valueCount(panel)))) \(panel.pluralLabel)" }
    func summary(_ panel: LibraryFilterPanel) -> String? { libraryFacetSelectionSummary(panel: panel, state: filters, libraryTitlesById: libraryTitlesById) }
    func topValues(_ panel: LibraryFilterPanel) -> String? { try? libraryFilterTopValuesLine(panel: panel, facets: facets, libraryTitlesById: libraryTitlesById) }
    func letters(_ panel: LibraryFilterPanel) -> ModelStringSet { libraryFilterLetters(panel: panel, state: filters, facets: facets, libraryTitlesById: libraryTitlesById) }
    func places(limit: Int) -> [LibraryFilterPlaceRow] { (try? libraryFilterPlaceRows(state: filters, facets: facets, limit: limit)) ?? [] }
    func placeShare(_ row: LibraryFilterPlaceRow, rows: [LibraryFilterPlaceRow]) -> Double? {
        guard let biggest = rows.map({ $0.count ?? 0 }).max(), biggest > 0 else { return nil }
        return Double(row.count ?? 0) / Double(biggest)
    }
    var timeline: [AppTimelineEntry] { libraryFilterTimelineRows(state: filters, facets: facets).map { .init(key: $0.value, label: $0.value, count: $0.count.map { Int32(clamping: $0) }, selected: $0.selected, period: $0.period) } }
    var lengthTiles: [AppTile] {
        let picked = libraryLengthBuckets(range: filters.pages)
        return LibraryLengthBucket.allCases.enumerated().map { index, bucket in
            .init(key: String(index), label: bucket.label, supporting: "\(bucket.pagesLabel) · \(appCount(Int32(clamping: (try? bucket.count(histogram: facets.pages)) ?? 0)))", selected: picked?.contains(bucket) == true)
        }
    }
    func toggleLength(_ tile: AppTile) {
        guard let index = Int(tile.key), LibraryLengthBucket.allCases.indices.contains(index) else { return }
        apply(filters.copy { $0.pages = libraryLengthRangeToggling(range: $0.pages, bucket: LibraryLengthBucket.allCases[index]) })
    }
}

public struct LibraryFilterSeriesCovers: Sendable {
    private let byTag: ModelStringMap<ReadableItem>
    private let byGenre: ModelStringMap<ReadableItem>
    private let bySeries: ModelStringMap<[ReadableItem]>
    private let progress: ModelStringMap<ItemProgressSummary>
    public let coverImageUrlProvider: LibraryCoverURLProvider
    public init(pool: [ReadableItem], progressByItemId: ModelStringMap<ItemProgressSummary>, coverImageUrlProvider: @escaping LibraryCoverURLProvider) {
        var groups = ModelStringMap<[ReadableItem]>()
        var jackets = ModelStringMap<ReadableItem>()
        var tags = ModelStringMap<ReadableItem>()
        for item in pool {
            let metadata = item.facetMetadata()
            for tag in metadata.tags + metadata.locations {
                if tags[rootLower(tag)] == nil { tags[rootLower(tag)] = item }
                if let country = libraryPlaceCountry(tag), tags[rootLower(country)] == nil {
                    tags[rootLower(country)] = item
                }
            }
            for genre in metadata.genres {
                let key = rootLower(genre)
                if jackets[key] == nil { jackets[key] = item }
            }
            if let series = metadata.series.first { groups[rootLower(series), default: []].append(item) }
        }
        for key in groups.keys { groups[key] = (groups[key] ?? []).sorted {
            let a = $0.publishedYear ?? Int(Int32.max), b = $1.publishedYear ?? Int(Int32.max)
            return a == b ? textLess(rootLower($0.title), rootLower($1.title)) : a < b
        } }
        byTag = tags
        byGenre = jackets
        bySeries = groups; progress = progressByItemId; self.coverImageUrlProvider = coverImageUrlProvider
    }
    func tagCover(_ name: String) -> ReadableItem? { byTag[rootLower(name)] }
    func genreCover(_ name: String) -> ReadableItem? { byGenre[rootLower(name)] }
    public func booksOf(_ series: String) -> [ReadableItem] { bySeries[rootLower(series)] ?? [] }
    public func readCountOf(_ series: String) -> Int { booksOf(series).filter { progress[$0.id]?.isComplete == true }.count }
}
