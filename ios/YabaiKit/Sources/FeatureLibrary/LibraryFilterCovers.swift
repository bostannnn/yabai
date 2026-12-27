import CoreModel
import SwiftUI
import YabaiUI

/// Store offsets so the index shares the pool's storage, even for long series.
struct LibraryCoverIndex: Sendable {
    private let pool: [ReadableItem]
    private var byPanel: [LibraryFilterPanel: ModelStringMap<[Int]>] = [:]
    static let perValue = 3

    static func of(_ pool: [ReadableItem]) -> Self {
        var index = Self(pool: pool)
        let entries = pool.enumerated().map { ($0.offset, $0.element.facetMetadata()) }
        for (offset, about) in entries.sorted(by: { $0.1.genres.count < $1.1.genres.count }) {
            let places = about.tags + about.locations
            let countries = places.compactMap { libraryPlaceCountry($0) }
            let periods = about.tags.compactMap { libraryEraSlot($0)?.label }
            index.add(.Library, [pool[offset].libraryId], offset)
            index.add(.Genre, about.genres, offset)
            index.add(.Tag, places + countries + periods, offset)
            index.add(.Mood, about.moods, offset)
            index.add(.Author, about.authors + about.writers, offset)
            index.add(.Publisher, about.publishers, offset)
            index.add(.Language, about.languages.map { libraryLanguageName($0) }, offset)
            index.add(.Series, about.series.prefix(1), offset)
        }
        for key in index.byPanel[.Series]?.keys ?? [] {
            index.byPanel[.Series]?[key, default: []].sort {
                let left = pool[$0], right = pool[$1]
                let a = left.publishedYear ?? Int(Int32.max), b = right.publishedYear ?? Int(Int32.max)
                return a == b ? textLess(rootLower(left.title), rootLower(right.title)) : a < b
            }
        }
        return index
    }

    private mutating func add(_ panel: LibraryFilterPanel, _ values: some Sequence<String>, _ offset: Int) {
        for value in values {
            let key = rootLower(value)
            if panel != .Series, let existing = byPanel[panel]?[key],
               existing.count >= Self.perValue || existing.last == offset { continue }
            byPanel[panel, default: [:]][key, default: []].append(offset)
        }
    }

    func books(_ panel: LibraryFilterPanel, _ value: String, limit: Int = .max) -> [ReadableItem] {
        let key: LibraryFilterPanel = panel == .SetIn || panel == .When ? .Tag : panel
        let offsets = byPanel[key]?[rootLower(value)] ?? []
        return offsets.prefix(max(0, limit)).map { pool[$0] }
    }
}

@MainActor @Observable public final class LibraryFilterCovers {
    private let pool: [ReadableItem]
    private var index: LibraryCoverIndex?
    @ObservationIgnored private var preparing = false
    let showing: () -> [ReadableItem]
    private let progress: () -> ModelStringMap<ItemProgressSummary>
    private let provider: LibraryCoverURLProvider
    private let fetch: LibraryCoverVisibleAction

    public init(pool: [ReadableItem], progress: @escaping () -> ModelStringMap<ItemProgressSummary> = { [:] },
                showing: @escaping () -> [ReadableItem] = { [] },
                coverImageUrlProvider: @escaping LibraryCoverURLProvider,
                onCoverVisible: @escaping LibraryCoverVisibleAction) {
        self.pool = pool
        self.progress = progress
        self.showing = showing
        provider = coverImageUrlProvider
        fetch = onCoverVisible
    }

    // Search has its own projection. Comparing equal, separately allocated pools can be expensive.
    @concurrent func matches(_ items: [ReadableItem]) async -> Bool { pool == items }

    @concurrent private static func build(_ pool: [ReadableItem]) async -> LibraryCoverIndex {
        LibraryCoverIndex.of(pool)
    }

    func prepare() async {
        guard index == nil, !preparing, !Task.isCancelled else { return }
        preparing = true
        // The pool is immutable. A reopened sheet can reuse this result even if the first one closed.
        index = await Self.build(pool)
        preparing = false
    }

    func books(_ panel: LibraryFilterPanel, _ value: String, limit: Int = .max) -> [ReadableItem] {
        index?.books(panel, value, limit: limit) ?? []
    }

    func readCount(_ series: String, shown: Int?) -> Int {
        let issues = books(.Series, series)
        guard issues.count == shown else { return 0 }
        let summaries = progress()
        return issues.count { summaries[$0.id]?.isComplete == true }
    }

    func cover(_ book: ReadableItem) -> some View {
        VisibleResolvedLibraryCover(item: book, coverImageUrlProvider: provider, onCoverVisible: fetch,
                                    showReadBadge: false)
    }
}

extension EnvironmentValues {
    @Entry var filterCoversArrived = true
}

struct LibraryValueJackets: View {
    @Environment(\.filterCoversArrived) private var arrived
    let covers: LibraryFilterCovers
    let panel: LibraryFilterPanel
    let value: String
    var width = LoopJacketDefaults.row
    var grid = false
    var picked = false

    var body: some View {
        let slots = grid ? 2 : LibraryCoverIndex.perValue
        let books = arrived ? covers.books(panel, value, limit: slots) : []
        LoopJackets(count: books.count, width: grid ? LoopJacketDefaults.grid : width,
                    slots: slots, picked: picked) { index in
            if books.indices.contains(index) { covers.cover(books[index]) }
        }
    }
}
