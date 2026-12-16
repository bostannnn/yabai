#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI

@testable import FeatureLibrary

@MainActor struct LibraryHeadingRenderAddedTests {
  @Test("Added: count stacks before Filters scrolls, sort stays whole and Filters opens",
        arguments: [440, 393, 375])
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
    let controls = HStack(spacing: AppLayout.headingGap) {
      LibraryFiltersChip(appliedCount: 0, enabled: true) {}
      LibraryBrowseOptionsSelector(state: LibraryBrowseControlsState(sortMode: .LAST_READ))
    }.fixedSize()
    let heading = AppSectionHeading("All books", count: "2,190").fixedSize()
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
    let actions = label == "Issues" ? AnyView(LibraryFilterChips(state: state, browse: browse))
      : LibraryScreenSlots().headingActions?(state)
    let filters = LibraryFiltersChip(appliedCount: filtered ? 1 : 0, enabled: true) {}.fixedSize()
    let sort = LibraryBrowseOptionsSelector(state: browse).fixedSize()
    let inline = AppSectionHeading(heading.title, count: heading.count).fixedSize()
    // SwiftUI snaps sizes and positions to the backing pixel grid (half points on a 2x screen); the expected values
    // are snapped the same way, so the test holds at any scale (slice 75: a 2x run saw 97.5 for a 97.66 chip).
    let grid = headingRenderScale()
    func snap(_ value: CGFloat) -> CGFloat { (value * grid).rounded() / grid }
    let rawChipWidth = NSHostingView(rootView: filters).fittingSize.width
    let chipWidth = snap(rawChipWidth)
    let rawRight = width - AppLayout.gutter - NSHostingView(rootView: sort).fittingSize.width - AppLayout.headingGap
    let right = snap(rawRight)
    // The layout decides on unrounded sizes; only the expected frames are snapped.
    let stacked = NSHostingView(rootView: inline).fittingSize.width + AppLayout.gutter + AppLayout.controlInset + rawChipWidth > rawRight
    let title = AppSectionHeading(heading.title, count: heading.count, countBelow: stacked).fixedSize()
    let size = NSHostingView(rootView: title).fittingSize
    let left = snap(AppLayout.gutter + size.width + AppLayout.controlInset)
    let height = max(size.height, AppLayout.chipHeight)
    let context = "\(width) \(heading.title) \(label)"
    // The reference uses unconstrained controls. Only clip Filters when the stacked row runs out of space.
    var environment = EnvironmentValues()
    environment.appTheme = DesignTokens.paper
    let colors = environment.loopColors
    let pair = VStack(spacing: 0) {
      HStack { libraryHeadingContent(heading, actions: actions) }.frame(height: height)
      HStack(spacing: 0) {
        title
        Spacer(minLength: AppLayout.controlInset)
        HStack(spacing: 0) {
          filters.frame(width: min(chipWidth, right - left), alignment: .leading).clipped()
          Rectangle().fill(colors.hair)
            .frame(width: AppLayout.hairline, height: AppLayout.smallIcon).frame(width: AppLayout.headingGap)
          sort
        }.environment(\.joinedChips, true)
          .background(colors.raised, in: Capsule())
      }.frame(height: height)
    }.padding(.horizontal, AppLayout.gutter).frame(width: width)
      .appTheme(DesignTokens.paper).background(DesignTokens.paper.colors[.surface].color)
    let mount = ScreenTestMount(pair)
    defer { mount.close() }
    mount.window.setContentSize(CGSize(width: width, height: 2 * height))
    func findScroll(_ view: NSView) -> NSScrollView? {
      if let scroll = view as? NSScrollView { return scroll }
      return view.subviews.lazy.compactMap { findScroll($0) }.first
    }
    let scroll = try #require(findScroll(mount.host))
    try await mount.settle {
      let rect = scroll.convert(scroll.bounds, to: mount.host)
      return rect.width > 0 && abs(rect.maxX - right) <= 1 / grid && scroll.documentView != nil
    }
    mount.host.displayIfNeeded()
    let bitmap = try #require(mount.host.bitmapImageRepForCachingDisplay(in: mount.host.bounds))
    mount.host.cacheDisplay(in: mount.host.bounds, to: bitmap)
    let image = try #require(bitmap.cgImage)
    let scale = CGFloat(image.width) / width
    func difference(_ start: CGFloat, _ end: CGFloat) throws -> Int {
      let rect = CGRect(x: start * scale, y: 0, width: (end - start) * scale, height: CGFloat(image.height) / 2)
      let actual = try screenImagePixels(try #require(image.cropping(to: rect)))
      let ideal = try #require(image.cropping(to: rect.offsetBy(dx: 0, dy: rect.height)))
      return screenPixelDifference(actual, try screenImagePixels(ideal))
    }
    let viewport = scroll.convert(scroll.bounds, to: mount.host)
    let document = try #require(scroll.documentView)
    // fittingSize rounds to whole points. Validate the actual chip and right edge independently
    // before using the rendered width to check for any clipping of a chip that fits.
    #expect(abs(document.bounds.width - chipWidth) <= 1 / grid, "Filters width, \(context)")
    let expectedLeft = max(left, right - document.bounds.width)
    // Centering an odd pixel height in an even slot can land half a pixel off center.
    #expect(abs(viewport.midY - height / 2) <= 0.5 / grid)
    #expect(abs(viewport.minX - expectedLeft) <= 1 / grid && abs(viewport.maxX - right) <= 1 / grid, "Filters viewport \(viewport.minX)...\(viewport.maxX) vs \(expectedLeft)...\(right), stacked \(stacked), \(context)")
    #expect(abs(viewport.height - AppLayout.chipHeight) <= 1 / grid)
    // Exact pixel equality with the reference row holds only at 1x: at 2x a chip at a third of a point antialiases
    // differently in the two rows. The frames above and the Filters click below run at every scale.
    if grid == 1 {
      #expect(try difference(0, left) <= 1, "Heading and count, \(context)")
      #expect(try difference(right, width) <= 1, "Sort, \(context)")
      #expect(try difference(left, right) <= 1, "Filters, \(context)")
    }
    if !stacked { #expect(viewport.width >= document.bounds.width) }
    #expect(viewport.width > 0)
    #expect(!state.saved.isFilterSheetOpen)
    let visibleChip = document.convert(document.bounds, to: mount.host).intersection(viewport)
    #expect(abs(visibleChip.width - min(chipWidth, viewport.width)) <= 1 / grid)
    #expect(abs(visibleChip.maxX - right) <= 1 / grid)
    let point = CGPoint(x: visibleChip.midX, y: visibleChip.midY)
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
      let event = try #require(NSEvent.mouseEvent(with: type, location: mount.host.convert(point, to: nil),
        modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: mount.window.windowNumber,
        context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
      mount.window.sendEvent(event)
    }
    #expect(state.saved.isFilterSheetOpen, "Filters click, \(context)")
  }
}

/// The scale the test window renders at (1 where the process has no Retina screen, as in Codex's sandbox).
@MainActor private func headingRenderScale() -> CGFloat {
  NSWindow(contentRect: .zero, styleMask: [], backing: .buffered, defer: true).backingScaleFactor
}
#endif
