#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI

@testable import FeatureLibrary

@MainActor struct LibraryHeadingRenderAddedTests {
  @Test("Both catalog commands fit, wrap and stay independently tappable",
        arguments: [440, 393, 375, 320])
  func heading(width: Int) async throws {
    let labels: [(LibrarySortMode, String)] = [
      (.LAST_READ, "Last read"), (.DATE_ADDED, "Date added"), (.ISSUE_COUNT, "Number of issues"),
      (.TITLE, "Title"), (.PAGES, "Pages"), (.ISSUE_COUNT, "Issues"),
    ]
    for (mode, label) in labels {
      try await check(width: CGFloat(width), mode: mode, label: label, filtered: false)
    }
    for (mode, label) in labels.prefix(3) {
      try await check(width: CGFloat(width), mode: mode, label: label, filtered: true)
    }
  }

  @Test func lastReadAtInlineBoundary() async throws {
    let controls = LoopCommandPair() {
      LibraryFiltersChip(appliedCount: 0, enabled: true) {}
      LibraryBrowseOptionsSelector(state: LibraryBrowseControlsState(sortMode: .LAST_READ), catalogCommand: true)
    }.fixedSize()
    let heading = AppSectionHeading("All books", count: "2,190", titleStyle: LoopReadingLayout.catalogHeading).fixedSize()
    let boundary = NSHostingView(rootView: heading).fittingSize.width + AppLayout.controlInset
      + NSHostingView(rootView: controls).fittingSize.width + 2 * AppLayout.gutter
    let grid = headingRenderScale()
    let snapped = (boundary * grid).rounded(.up) / grid
    // `fittingSize` rounds each of the three measures up to a whole point on a 2x screen while the layout uses the
    // half-point sizes, so the estimate can sit up to 3 points high: check 3 points either side of it.
    for width in [snapped - 3, snapped + 3] {
      try await check(width: width, mode: .LAST_READ, label: "Last read", filtered: false)
    }
  }

  private func check(width: CGFloat, mode: LibrarySortMode, label: String, filtered: Bool) async throws {
    var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "home")
    input.totalItemCount = 2190
    input.sortMode = mode
    input.filterPanels = [.ReadingStatus, .Tag]
    if filtered {
      input.catalogKind = .Comics
      input.filters = .init(tags: ["History"])
      input.items = Array(repeating: screenItem(), count: 1234)
    }
    let state = LibraryScreenState(input: input)
    let heading = try #require(state.gridHeading(locale: Locale(identifier: "en_US")))
    #expect(heading.count == (filtered ? "1,234 of 2,190" : "2,190"))
    let browse = LibraryBrowseControlsState(sortMode: mode)
    browse.label = label
    let frames = CommandFrames()
    let actions = AnyView(LoopCommandPair {
      LibraryFiltersChip(appliedCount: state.appliedFilterCount, enabled: true) { state.openFilters(nil) }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("catalog")) } action: { frames.filter = $0 }
      LibraryBrowseOptionsSelector(state: browse, catalogCommand: true)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("catalog")) } action: { frames.sort = $0 }
    })
    let view = HStack { libraryHeadingContent(heading, actions: actions) }
      .padding(.horizontal, AppLayout.gutter)
      .frame(width: width)
      .frame(maxHeight: .infinity, alignment: .top)
      .coordinateSpace(name: "catalog")
      .appTheme(DesignTokens.paper)
    let mount = ScreenTestMount(view)
    defer { mount.close() }
    mount.window.setContentSize(CGSize(width: width, height: 300))
    try await mount.settle { frames.filter.width > 0 && frames.sort.width > 0 && abs(mount.host.bounds.width - width) <= 1 }
    let chip = frames.filter
    let sort = frames.sort
    let context = "\(width) \(label) filtered=\(filtered)"
    let tolerance: CGFloat = 1
    for rect in [chip, sort] {
      #expect(rect.minX >= AppLayout.gutter - tolerance, "\(context)")
      #expect(rect.maxX <= width - AppLayout.gutter + tolerance, "\(context)")
      #expect(rect.width >= 44 && rect.height >= 44, "\(context)")
    }
    #expect(sort.minX - chip.maxX >= AppLayout.controlInset - tolerance ||
            sort.minY - chip.maxY >= AppLayout.controlInset - tolerance, "\(context)")
    let idealFilter = NSHostingView(rootView: LibraryFiltersChip(appliedCount: state.appliedFilterCount, enabled: true) {}).fittingSize
    let idealSort = NSHostingView(rootView: LibraryBrowseOptionsSelector(state: browse, catalogCommand: true)).fittingSize
    #expect(abs(chip.width - idealFilter.width) <= tolerance)
    #expect(abs(sort.width - idealSort.width) <= tolerance || sort.height > idealSort.height, "\(context)")
    #expect(!state.saved.isFilterSheetOpen)
    let point = CGPoint(x: chip.midX, y: chip.midY)
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
      let event = try #require(NSEvent.mouseEvent(with: type, location: mount.host.convert(point, to: nil),
        modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: mount.window.windowNumber,
        context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
      mount.window.sendEvent(event)
    }
    #expect(state.saved.isFilterSheetOpen, "Filters click, \(context)")
  }
}

@MainActor private final class CommandFrames {
  var filter = CGRect.zero
  var sort = CGRect.zero
}

/// The scale the test window renders at (1 where the process has no Retina screen, as in Codex's sandbox).
@MainActor private func headingRenderScale() -> CGFloat {
  NSWindow(contentRect: .zero, styleMask: [], backing: .buffered, defer: true).backingScaleFactor
}
#endif
