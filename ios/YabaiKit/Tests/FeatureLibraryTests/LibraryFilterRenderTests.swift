#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LibraryFilterRenderTests {
    private enum Scene: String, CaseIterable {
        case overview, picked, series, length, sort, saved
    }

    private let names = ["Adventure", "Mystery", "Fantasy", "History", "Art", "Travel", "Humour",
                         "Romance", "Essays", "Science fiction", "Drama", "Biography", "Crime", "War",
                         "Classics", "Horror", "Fiction", "Poetry", "Memoir"]

    private func catalog() -> [ReadableItem] {
        (0..<120).map { i in
            let series = String(UnicodeScalar(65 + (i / 3) % 26)!) + " series \(i / 3)"
            return ReadableItem(id: String(i), sourceType: .GRIMMORY, libraryId: "1",
                title: "Volume \(i)", format: .EPUB,
                bookMetadata: .init(seriesName: series, genres: [names[i % names.count]]))
        }
    }

    private func surface(_ scene: Scene, _ screen: LibraryScreenState) -> some View {
        let series = distinctText(screen.input.filterPool.compactMap { $0.bookMetadata?.seriesName })
        let counts = LibraryFilterFacetCounts(formats: [.EPUB: 28, .PDF: 8], fileLocations: [.LOCAL: 18, .SERVER: 18],
            readingStatuses: [.NOT_STARTED: 19, .IN_PROGRESS: 9, .FINISHED: 8], libraries: ["1": 24, "2": 12],
            series: ModelStringMap(series.map { (rootLower($0), 3) }),
            genres: ModelStringMap(names.enumerated().map { (rootLower($1), names.count - $0) }))
        let facets = LibraryFilterFacets(formats: [.EPUB, .PDF], libraries: ["1", "2"], fileLocations: [.LOCAL, .SERVER],
            authors: ["Ruth Ware", "Oona Fitch"], series: series, genres: names, counts: counts,
            pages: .init(bars: [0, 0, 0, 0, 1, 2, 4, 3, 5, 6, 3, 2, 2, 1, 0], unknown: 7))
        let mode = LibraryFilterListMode(title: "Night journeys", primaryLabel: "Save changes",
            cancelLabel: "Discard", countBefore: 8, onSaveNamed: { _ in }, onPrimary: {}, onCancel: {})
        var picks = LibraryFilterState()
        if scene == .picked || scene == .saved { picks.genres = ["Adventure", "Fantasy"] }
        if scene == .saved || scene == .length { picks.pages = .init(min: 150, max: 299) }
        if scene == .series { picks.series = ["B series 1"] }
        let state = LibraryFilterSheetState(panels: AllLibraryFilterPanels, filters: picks, facets: facets,
            libraryTitlesById: ["1": "Books", "2": "Comics"], shownCount: picks.isEmpty ? 36 : 8, totalCount: 36,
            initialPanel: scene == .series ? .Series : scene == .length ? .Pages : nil,
            listMode: scene == .saved ? mode : nil, onSaveAsList: {})
        return LibraryFilterSurface(state: state, covers: screen.filterCovers, editingRules: .constant(false))
    }

    @ViewBuilder private func page(_ scene: Scene, _ screen: LibraryScreenState) -> some View {
        if scene == .sort {
            let sort = LibraryBrowseControlsState(sortMode: .LAST_READ, onCoverAsPrintedChanged: { _ in })
            AppSheetLayout(title: "Sort and display", height: .content) {
                LibraryBrowseOptionsContent(state: sort)
            } primaryAction: { LoopPrimaryAction("Done", icon: .Check, action: sort.dismiss) }
        } else {
            surface(scene, screen)
        }
    }

    @Test(arguments: [375, 402])
    func phonePages(width: Int) async throws {
        let pool = catalog()
        var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "render", items: Array(pool.suffix(3)))
        input.filterPool = pool
        input.actionContext.progressByItemId["3"] = .init(label: "Finished", fraction: 1, isFinished: true)
        let screen = LibraryScreenState(input: input)
        screen.coverURL = { _, _ in nil }
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent(".build/filter-renders")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for theme in [DesignTokens.graphite, DesignTokens.paper] {
            for size in [DynamicTypeSize.large, .accessibility3] {
                for scene in Scene.allCases {
                    var visible = Set<String>()
                    screen.onCoverVisible = { item, _ in visible.insert(item.id) }
                    let content = page(scene, screen).environment(\.loopSheet, true)
                        .frame(width: CGFloat(width), height: 812, alignment: .bottom)
                        .background(theme.colors.background.color)
                        .appDynamicType().dynamicTypeSize(size).appTheme(theme)
                    let mount = ScreenTestMount(content)
                    defer { mount.close() }
                    mount.window.setContentSize(.init(width: CGFloat(width), height: 812))
                    if scene == .overview || scene == .picked || scene == .series {
                        let header = Set(input.items.map(\.id))
                        let showsHeader = scene != .series && !size.isAccessibilitySize
                        try await mount.settle {
                            !visible.isSubset(of: header) && (!showsHeader || visible.isSuperset(of: header))
                        }
                        if !showsHeader { #expect(visible.isDisjoint(with: header)) }
                        #expect(visible.count < pool.count)
                        if scene == .series {
                            #expect(visible.isSuperset(of: ["3", "4", "5"]))
                            #expect(!visible.contains("77"))
                        }
                    }
                    mount.host.layoutSubtreeIfNeeded()
                    let bounds = mount.host.bounds
                    #expect(bounds.width == CGFloat(width))
                    let bitmap = try #require(mount.host.bitmapImageRepForCachingDisplay(in: bounds))
                    mount.host.cacheDisplay(in: bounds, to: bitmap)
                    let png = try #require(bitmap.representation(using: .png, properties: [:]))
                    #expect(png.count > 5000)
                    let file = "\(scene.rawValue)-\(theme.id)-\(width)-\(size).png"
                    try png.write(to: directory.appendingPathComponent(file))
                }
            }
        }
    }
}
#endif
