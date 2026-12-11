#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LibraryTagSheetOverflowRound2Tests {
    @Test func japanSheetFitsCompactContainerAndScrollsToLastAction() async throws {
        let sorting = LibraryTagSorting().with([.init(field: .TAG, name: "Japan", choice: .init(kind: .PLACE, region: .ASIA))])
        let state = LibraryTagSortSheetState(target: .init(source: .GRIMMORY, field: .TAG, name: "Japan"),
            sorting: sorting, onSort: { _, _ in }, onFilterByTag: { _ in })
        try await state.loadBooks((1...5).map { slice55Book(String($0)) })
        let geometry = TagSheetGeometry()
        let mount = ScreenTestMount(
            AppSheetLayout(title: state.target.name, subtitle: state.subtitle, height: .content) {
                LibraryTagSortContent(state: state)
            }.onGeometryChange(for: CGSize.self) { $0.size } action: { geometry.size = $0 }
                .frame(width: 375, height: 667, alignment: .top).appTheme(DesignTokens.graphite)
        )
        defer { mount.close() }
        try await mount.settle { geometry.size.height > 0 }
        #expect(geometry.size.height <= 667)
        let scroll = try #require(tagSheetScrolls(mount.host).first)
        let document = try #require(scroll.documentView)
        #expect(document.bounds.height > scroll.contentView.bounds.height)
        let headerHeight = geometry.size.height - scroll.frame.height
        #expect(headerHeight > 0)
        // Scroll the actual kit body to its end, where Filter by it is followed only by section padding.
        document.scroll(NSPoint(x: 0, y: document.bounds.maxY - scroll.contentView.bounds.height))
        scroll.reflectScrolledClipView(scroll.contentView)
        try await mount.settle { abs(scroll.documentVisibleRect.maxY - document.bounds.maxY) < 1 }
        #expect(geometry.size.height <= 667)
        #expect(geometry.size.height - scroll.frame.height == headerHeight)
        #expect(state.shownBooks.count == 5 && state.onFilterByTag != nil)
        print("Japan sheet: height=\(geometry.size.height), document=\(document.bounds.height), visible=\(scroll.contentView.bounds.height), reachedBottom=\(abs(scroll.documentVisibleRect.maxY - document.bounds.maxY) < 1)")
    }
}
@MainActor @Observable private final class TagSheetGeometry { var size = CGSize.zero }
@MainActor private func tagSheetScrolls(_ view: NSView) -> [NSScrollView] {
    (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap(tagSheetScrolls)
}
#endif
