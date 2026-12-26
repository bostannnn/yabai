#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
@testable import YabaiUI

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

#if os(macOS)
extension LibraryHeadingRenderAddedTests {
  private struct InlineHeadingProbe: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
      subviews.first?.sizeThatFits(proposal) ?? .zero
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
      // SwiftUI also probes the minimum size with zero before the render.
      if proposal.width != 0 {
        #expect(proposal.width == nil, "An inline heading must keep its ideal proposal during placement")
      }
      subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: proposal)
    }
  }

  @Test func inProgressPlacementKeepsTheIdealProposal() throws {
    let pair = LoopCommandPair(spread: true) {
      InlineHeadingProbe {
        AppSectionHeading("In progress", count: "8", titleStyle: LoopReadingLayout.catalogHeading, onChoose: {})
      }
      LoopCatalogGroup {
        LibraryFiltersChip(appliedCount: 0, enabled: true) {}
        LoopCatalogCommand("Sort", icon: .SwapVert) {}
      }
    }
    let renderer = ImageRenderer(content: pair)
    renderer.proposedSize = .init(width: 370, height: nil)
    let image = try #require(renderer.cgImage)
    #expect(image.height == Int(AppLayout.iconTouchSize))
  }

  @Test func menuHeadingInkStartsAtTheGutterAndFitsBesideCommands() throws {
    let names = ["All books", "All comics", "All titles", "In progress", "Not started",
                 "On this device", "Harbour Press", "Night Comics"]
    for (size, scale) in [(DynamicTypeSize.large, 1.0), (.xxxLarge, 1.35), (.accessibility3, 2.0)] {
      func draw(_ view: some View, width: CGFloat? = nil) throws -> CGImage {
        let renderer = ImageRenderer(content: view.appTheme(DesignTokens.paper)
          .environment(\.dynamicTypeSize, size).environment(\.appTypeScale, scale))
        renderer.proposedSize = .init(width: width, height: nil)
        renderer.scale = 2
        return try #require(renderer.cgImage)
      }
      func ink(_ image: CGImage, upTo end: Int) throws -> Int {
        let data = try #require(image.dataProvider?.data)
        let pixels = try #require(CFDataGetBytePtr(data))
        for x in 0..<min(40, image.width) {
          for y in 0..<min(end, image.height) where pixels[y * image.bytesPerRow + x * image.bitsPerPixel / 8 + 3] > 50 {
            return x
          }
        }
        return image.width
      }
      let actions = AnyView(LoopCatalogGroup {
        LibraryFiltersChip(appliedCount: 0, enabled: true) {}
        LoopCatalogCommand("Sort", icon: .SwapVert) {}
      })
      let controls = try draw(actions)
      for name in names {
        for count in ["8", "21", "257", "1,474"] + (name == "In progress" ? ["2 of 8"] : []) {
          let choice = LibraryViewChoice(view: .All, title: name, count: count, selected: true, enabled: true, filters: .init())
          let heading = LibraryGridHeading(title: name, count: count, choices: [choice])
          let ideal = try draw(LibraryViewHeading(heading: heading, onFilterStateChanged: { _ in }).fixedSize())
          let edge = try ink(ideal, upTo: ideal.height)
          for width: CGFloat in [343, 361, 370, 408] {
            let pair = try draw(libraryHeadingContent(heading, actions: actions), width: width)
            let context = "\(name) \(count) at \(width), \(size)"
            let left = try ink(pair, upTo: ideal.height)
            // At 2x, the bottom of the sloping A can move by three pixels with vertical snapping.
            #expect(abs(left - edge) <= 3 && left <= 10, "\(context)")
            #expect(pair.width == Int(width * 2), "\(context)")
            if ideal.width + controls.width <= Int((width - AppLayout.controlInset) * 2) {
              #expect(pair.height <= max(ideal.height, controls.height) + 1, "\(context)")
            }
          }
        }
      }
    }
  }

  /// An iPhone draws three pixels to a point. The heading's width, rounded to them, must not cost it its one line.
  @Test(arguments: [2.0, 3.0]) func headingThatFitsStaysOnOneLineAtTheGutter(pixels: Double) throws {
    for name in ["All books", "All comics", "All titles", "In progress", "Not started", "On this device", "Night Comics"] {
      for count in ["1", "8", "11", "21", "257"] {
        let choice = LibraryViewChoice(view: .All, title: name, count: count, selected: true, enabled: true, filters: .init())
        let heading = LibraryGridHeading(title: name, count: count, choices: [choice])
        let row = libraryHeadingContent(heading, actions: AnyView(Color.clear.frame(width: 60, height: 44)))
        let renderer = ImageRenderer(content: row.appTheme(DesignTokens.paper))
        renderer.proposedSize = .init(width: 370, height: nil)
        renderer.scale = pixels
        let image = try #require(renderer.cgImage)
        let data = try #require(image.dataProvider?.data)
        let bytes = try #require(CFDataGetBytePtr(data))
        func inked(_ x: Int, _ y: Int) -> Bool { bytes[y * image.bytesPerRow + x * image.bitsPerPixel / 8 + 3] > 50 }
        let left = (0..<image.width).first { x in (0..<image.height).contains { inked(x, $0) } }
        #expect(Double(left ?? image.width) <= 3 * pixels, "\(name) \(count)")
        // The letters end above this line. A second one would not.
        let foot = Int(38 * pixels)..<image.height
        #expect(!(0..<image.width).contains { x in foot.contains { inked(x, $0) } }, "\(name) \(count)")
      }
    }
  }

  /// While the books load there is nothing to choose from, and the name is plain. The grid under it must not move.
  @Test func plainHeadingIsAsTallAsTheMenu() throws {
    func height(_ heading: LibraryGridHeading) throws -> Int {
      let row = libraryHeadingContent(heading, actions: AnyView(Color.clear.frame(width: 60, height: 44)))
      let renderer = ImageRenderer(content: row.appTheme(DesignTokens.paper))
      renderer.proposedSize = .init(width: 370, height: nil)
      return try #require(renderer.cgImage).height
    }
    let choice = LibraryViewChoice(view: .All, title: "All comics", count: "5", selected: true, enabled: true, filters: .init())
    let loading = try height(LibraryGridHeading(title: "All titles", count: nil))
    #expect(try loading == height(LibraryGridHeading(title: "All comics", count: "5", choices: [choice])))
  }

  @Test func longLibraryNameAndCommandsStayInside375PointPage() throws {
    let name = String(repeating: "Northern Passage Library and Archives ", count: 6)
    let heading = libraryGridHeading(kind: .Mixed, source: .KAVITA, filters: .init(libraries: ["1"]),
      searchActive: false, choosesView: true, viewCounts: [.All: 1474, .Library("1"): 474, .Library("2"): 1000],
      libraryTitlesById: ["1": name, "2": "Comics"], shownCount: 474, totalCount: 1474)
    for theme in [DesignTokens.graphite, DesignTokens.paper, DesignTokens.highContrast] {
      for size in [DynamicTypeSize.large, .accessibility3] {
        let actions = AnyView(LoopCatalogGroup {
          LibraryFiltersChip(appliedCount: 0, enabled: true) {}
          LoopCatalogCommand("Sort", icon: .SwapVert) {}
        })
        let row = libraryHeadingContent(heading, actions: actions)
          .padding(.horizontal, AppLayout.gutter)
          .appTheme(theme).environment(\.dynamicTypeSize, size)
          .environment(\.appTypeScale, size.isAccessibilitySize ? 2 : 1)
        let renderer = ImageRenderer(content: row)
        renderer.proposedSize = .init(width: 375, height: nil)
        let image = try #require(renderer.cgImage)
        #expect(image.width == 375)
        #expect(image.height >= 48 + 44)
        let data = try #require(image.dataProvider?.data)
        let pixels = try #require(CFDataGetBytePtr(data))
        let step = image.bitsPerPixel / 8
        let gutter = Int(AppLayout.gutter) - 1
        var left = image.width, right = 0
        for y in 0..<image.height {
          for x in 0..<image.width where pixels[y * image.bytesPerRow + x * step + 3] > 0 {
            left = min(left, x)
            right = max(right, x)
          }
        }
        #expect(left >= gutter && left < 40)
        #expect(right < image.width - gutter && right > 150)
      }
    }
  }
}
#endif
