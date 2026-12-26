import CoreModel
import Foundation
import Testing
@testable import FeatureLibrary

/// The non-serialized inputs below mirror IosFilterFixtureTest.options().
struct LibraryFilterOverviewFixtureTest {
    private struct Sample<Input: Decodable, Output: Decodable>: Decodable {
        let input: Input
        let output: Output
    }
    private struct Order: Decodable { let panels: [String] }
    private struct Panel: Decodable { let panel: String }
    private struct Presentation: Decodable { let opensInPlace: Bool; let label: String }
    private struct Option: Decodable, Equatable { let label: String; let count: Int?; let selected: Bool }
    private struct Options: Decodable { let panel: String; let state: State; let counted: Bool; let limit: Int }
    private struct Picks: Decodable { let panel: String; let state: State }
    private struct Line: Decodable { let total: Int?; let read: Int }
    private struct ReadState: Decodable { let fraction: Float?; let isFinished: Bool }
    private struct Key: Decodable { let panel, value: String }
    private struct Book: Decodable {
        let id, title, library: String
        let year: Int?
        let series: String?
        let authors, genres, tags, moods, publishers, languages: [String]
        var item: ReadableItem {
            .init(id: id, sourceType: .GRIMMORY, libraryId: library, title: title, format: .EPUB,
                  publishedYear: year, bookMetadata: .init(authors: authors, seriesName: series,
                  publishers: publishers, genres: genres, tags: tags, languages: languages, moods: moods))
        }
    }
    private struct Bounds: Decodable { let min, max: Int?; let includeUnknown: Bool }
    private struct State: Decodable {
        let formats, libraries, fileLocations, readingStatuses, authors, series, publishers: [String]
        let genres, tags, languages, places, times, moods: [String]
        let pages: Bounds?
        func filters() throws -> LibraryFilterState {
            let formats = try formats.map { try #require(FormatType(rawValue: $0)) }
            let locations = try fileLocations.map { try #require(LibraryFileLocation(rawValue: $0)) }
            let statuses = try readingStatuses.map { try #require(LibraryReadingStatus(rawValue: $0)) }
            return .init(formats: .init(formats), libraries: .init(libraries), fileLocations: .init(locations),
                         readingStatuses: .init(statuses),
                         pages: pages.map { .init(min: $0.min, max: $0.max, includeUnknown: $0.includeUnknown) },
                         authors: .init(authors), series: .init(series), publishers: .init(publishers),
                         genres: .init(genres), tags: .init(tags), languages: .init(languages),
                         places: .init(places), times: .init(times), moods: .init(moods))
        }
    }
    private struct Fixture: Decodable {
        struct Functions: Decodable {
            let overviewOrder: [Sample<Order, [String]>]
            let panel: [Sample<Panel, Presentation>]
            let sectionOptions: [Sample<Options, [Option]>]
            let rowPicks: [Sample<Picks, String?>]
            let seriesLine: [Sample<Line, String?>]
            let readState: [Sample<ReadState, String?>]
            let books: [Book]
            let coverBooks: [Sample<Key, [String]>]
        }
        let functions: Functions
    }
    private let titles: ModelStringMap<String> = ["1": "Fiction", "2": "Comics", "8": "Essays"]
    private func facets(_ counted: Bool) -> LibraryFilterFacets {
        let genres = ["Art", "Comics", "Fantasy", "History", "Humour", "Poetry", "War", "Western"]
        var result = LibraryFilterFacets(formats: [.CBZ, .PDF, .EPUB], libraries: ["8", "1", "2"],
                                          fileLocations: LibraryFileLocation.allCases, genres: genres)
        if counted {
            result.counts = .init(formats: [.EPUB: 28, .PDF: 4], fileLocations: [.LOCAL: 3],
                readingStatuses: [.FINISHED: 12, .NOT_STARTED: 16], libraries: ["1": 17, "2": 4, "8": 15],
                genres: ModelStringMap(genres.map { (rootLower($0), $0.utf16.count) }))
        }
        return result
    }

    @Test func kotlinFixtures() throws {
        let url = try #require(Bundle.module.url(forResource: "LibraryFilterOverview", withExtension: "json", subdirectory: "Fixtures"))
        let cases = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url)).functions
        let sizes = [cases.overviewOrder.count, cases.panel.count, cases.sectionOptions.count, cases.rowPicks.count,
                     cases.seriesLine.count, cases.books.count, cases.coverBooks.count]
        #expect(sizes == [58, 14, 60, 70, 35, 7, 32])
        #expect(cases.readState.count == 15)
        for sample in cases.readState {
            let progress = sample.input.fraction.map {
                ItemProgressSummary(label: "", fraction: $0, isFinished: sample.input.isFinished)
            }
            #expect(try librarySearchReadState(progress: progress) == sample.output)
        }
        for sample in cases.overviewOrder {
            let panels = try sample.input.panels.map { try #require(LibraryFilterPanel(rawValue: $0)) }
            #expect(libraryFilterOverviewOrder(panels).map(\.rawValue) == sample.output)
        }
        for sample in cases.panel {
            let panel = try #require(LibraryFilterPanel(rawValue: sample.input.panel))
            #expect(panel.opensInPlace == sample.output.opensInPlace)
            #expect(panel.sectionLabel == sample.output.label)
        }
        for sample in cases.sectionOptions {
            let input = sample.input
            let panel = try #require(LibraryFilterPanel(rawValue: input.panel))
            let options = try libraryFilterSectionOptions(panel: panel, state: input.state.filters(),
                facets: facets(input.counted), libraryTitlesById: titles, limit: input.limit)
            let actual = options.map { Option(label: $0.label, count: $0.count, selected: $0.selected) }
            #expect(actual == sample.output, "\(panel)")
        }
        for sample in cases.rowPicks {
            let panel = try #require(LibraryFilterPanel(rawValue: sample.input.panel))
            let state = try sample.input.state.filters()
            #expect(libraryFilterRowPicks(panel: panel, state: state, libraryTitlesById: titles, locale: libraryTestLocale) == sample.output)
        }
        for sample in cases.seriesLine {
            #expect(libraryFilterSeriesLine(sample.input.total, sample.input.read) == sample.output)
        }
        let index = LibraryCoverIndex.of(cases.books.map(\.item))
        for sample in cases.coverBooks {
            let panel = try #require(LibraryFilterPanel(rawValue: sample.input.panel))
            #expect(index.books(panel, sample.input.value).map(\.id) == sample.output, "\(panel) \(sample.input.value)")
        }
    }
}
