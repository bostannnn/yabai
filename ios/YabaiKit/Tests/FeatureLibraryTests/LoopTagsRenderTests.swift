#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LoopTagsRenderTests {
    @Test func suggestionsAndPlaceClassification() async throws {
        let books = [
            slice55Book(tags: ["Japan", "1930s", "Debut", "Mystery", "London"]),
            slice55Book("2"), slice55Book("3"), slice55Book("4"),
        ]
        var changes: [LibraryTagSortChange] = []
        let state = LibraryTagsSettingsState(source: .GRIMMORY, sourceOrder: [.GRIMMORY], items: books,
            sortingBySource: [:], onSort: { source, edits in
                #expect(source == .GRIMMORY)
                changes.append(contentsOf: edits)
            })
        try await state.recompute()
        #expect(state.newEntries.count == 5)
        try await capture(ScrollView {
            LibraryTagsSettingsContent(state: state).padding(AppLayout.inset)
        }, "tags")
        let japan = try #require(state.newEntries.first { $0.name == "Japan" })
        state.open(japan)
        let sheet = try #require(state.tagSheet)
        try await sheet.loadBooks(books)
        #expect(sheet.shown.kind == .THEME)
        sheet.selectKind(.PLACE)
        state.updateSortings([.GRIMMORY: LibraryTagSorting().with(changes)])
        #expect(sheet.shown.region == .ASIA)
        #expect(sheet.shownBooks.count == 4)
        try await capture(AppSheetLayout(title: sheet.target.name, subtitle: sheet.subtitle, height: .content) {
            LibraryTagSortContent(state: sheet)
        } primaryAction: {
            LoopDoneButton(action: sheet.dismiss)
        }.environment(\.loopSheet, true), "tag")
        sheet.dismiss()
        #expect(state.tagSheet == nil)
        try await state.recompute()
        state.acceptAll()
        #expect(changes.count == 5)
        state.selectSource(.KAVITA)
        #expect(state.newEntries.isEmpty)
    }

    private func capture(_ view: some View, _ name: String) async throws {
        let mount = ScreenTestMount(view.frame(width: 393, height: 700, alignment: .top)
            .appTheme(DesignTokens.graphite).background(DesignTokens.graphite.colors.background.color))
        defer { mount.close() }
        await Task.yield()
        mount.host.layoutSubtreeIfNeeded()
        let rect = mount.host.bounds
        let image = try #require(mount.host.bitmapImageRepForCachingDisplay(in: rect))
        mount.host.cacheDisplay(in: rect, to: image)
        let data = try #require(image.representation(using: .png, properties: [:]))
        let base = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent(".build/loop-tags-renders")
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        try data.write(to: base.appendingPathComponent(name + ".png"))
    }
}
#endif
