import CoreModel
import Observation

/// The produceState work from rememberLibraryFilterFacetsWithTags, owned by a view task.
@MainActor @Observable public final class LibraryFilterFacetsState {
    public private(set) var value: LibraryFilterFacets?
    @ObservationIgnored private var revision = 0
    public init() {}
    public func resolve(pool: [ReadableItem], filters: LibraryFilterState, sorting: LibraryTagSorting?,
                        statuses: ModelStringMap<LibraryReadingStatus>, pages: ModelStringMap<Int>, localIDs: ModelStringSet) async throws {
        revision += 1; let ticket = revision
        guard !pool.isEmpty, let sorting else { value = nil; return }
        let next = await Self.compute(pool, filters, sorting, statuses, pages, localIDs)
        try Task.checkCancellation()
        guard ticket == revision else { return }
        value = next
    }
    @concurrent private static func compute(_ pool: [ReadableItem], _ filters: LibraryFilterState, _ sorting: LibraryTagSorting,
                                            _ statuses: ModelStringMap<LibraryReadingStatus>, _ pages: ModelStringMap<Int>, _ localIDs: ModelStringSet) async -> LibraryFilterFacets {
        buildLibraryTagFilterFacets(items: pool, filters: filters, tagKindOf: sorting.kindOf,
                                   downloadedRemoteItemIds: localIDs, readingStatusProvider: { statuses[$0.id] },
                                   pageCountProvider: { pages[$0.id] })
    }
}
