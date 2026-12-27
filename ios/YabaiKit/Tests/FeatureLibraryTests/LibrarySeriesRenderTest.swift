#if os(macOS)
import AppKit
import CoreModel
import FeatureReaderPreferences
import SwiftUI
import Synchronization
import Testing
import YabaiUI
@testable import FeatureLibrary

private final class StackPictures: LibraryCoverImageLoader {
  let pictures: [String: CGImage]
  let requests = Mutex<[LibraryCoverImageRequest]>([])

  @MainActor init() throws {
    var images: [String: CGImage] = [:]
    for (number, color) in [NSColor.red, .green, .blue, .orange, .purple].enumerated() {
      let context = try #require(CGContext(
        data: nil, width: 120, height: 180, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
      context.setFillColor(color.cgColor)
      context.fill(CGRect(x: 0, y: 0, width: 120, height: 180))
      context.setFillColor(CGColor(gray: 1, alpha: 0.75))
      context.fillEllipse(in: CGRect(x: 20, y: 62, width: 80, height: 80))
      for mark in 0...number {
        context.fill(CGRect(x: 20 + mark * 14, y: 20, width: 8, height: 25))
      }
      images["cover-\(number + 1)"] = try #require(context.makeImage())
    }
    pictures = images
  }

  func cachedImage(_ request: LibraryCoverImageRequest) -> CGImage? { pictures[request.imageURL] }
  func load(_ request: LibraryCoverImageRequest) async throws -> CGImage? {
    requests.withLock { $0.append(request) }
    return cachedImage(request)
  }
}

@MainActor struct LibrarySeriesRenderTest {
  private func screen(_ roots: [ReadableItem], manga: Bool = false) -> LibraryScreenState {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "tiles", items: roots)
    input.gridCellSizeDp = LibraryCoverSize.Large.cellSizeDp
    input.selectAnyItem = true
    input.actionContext.seriesReadingDirectionFor = { _ in manga ? .rtl : .ltr }
    return LibraryScreenState(input: input)
  }

  private func install(_ stack: LibrarySeriesStack, for root: ReadableItem, on screen: LibraryScreenState,
                       generation: Int64 = 1) async throws {
    try await screen.seriesStacks.update(
      targets: [root], generation: generation, resolve: { _ in [root.id: stack] }, current: { true })
  }

  #if DEBUG
  @Test func oneAnswerWakesOnlyItsTileOutOfSixty() async throws {
    let roots = try (1...60).map(stackRoot)
    let state = screen(roots)
    var counts: [String: Int] = [:]
    let probe = PileBodyProbe { counts[$0, default: 0] += 1 }
    let view = ZStack {
      ForEach(roots, id: \.id) { item in
        LibraryGridCoverCard(item: item, state: state).equatable().frame(width: 96)
      }
    }.environment(\.seriesTileBody, probe).appTheme(DesignTokens.graphite)
    let mount = ScreenTestMount(view)
    defer { mount.close() }
    try await mount.settle { counts.count == 60 }
    let before = counts
    let stack = try #require(librarySeriesStack(issues: stackIssues(), progressByItemId: [:]))
    try await install(stack, for: roots[30], on: state)
    try await mount.settle { counts != before }
    #expect(counts.filter { before[$0.key] != $0.value }.map(\.key) == ["tile-" + roots[30].id])
  }
  #endif

  @Test func frontAndTwoUnderCoversUseCorrectSizesAndStayDuringSelectionAndReplacement() async throws {
    let root = try stackRoot(4).copy { $0.coverUrl = "cover-2" }
    let state = screen([root])
    let pictures = try StackPictures()
    var signals: [String: LibraryCoverImageVariant] = [:]
    state.onCoverVisible = { item, variant in signals[item.id] = variant }
    let stack = try #require(librarySeriesStack(issues: stackIssues(), progressByItemId: [:]))
    try await install(stack, for: root, on: state)
    state.startSelection(item: root)
    let card = LibraryGridCoverCard(item: root, state: state)
    #expect(card.model.selection == true && card.model.id == root.id)
    let view = card.frame(width: 140).environment(\.libraryCoverImageLoader, pictures)
      .environment(\.displayScale, 1).appTheme(DesignTokens.graphite)
    let mount = ScreenTestMount(view)
    defer { mount.close() }
    try await mount.settle { signals.count == 3 && pictures.requests.withLock { $0.count >= 3 } }
    #expect(signals == ["1": .GridLarge, "2": .ShelfPreview, "3": .ShelfPreview])
    let requests = pictures.requests.withLock { $0 }
    #expect(requests.count == 3)
    #expect(requests.first { $0.imageURL == "cover-1" }?.size == libraryCoverImageRequestSize(.GridLarge))
    for request in requests where request.imageURL != "cover-1" {
      #expect(request.size.width <= 140 && request.size.height <= 210)
    }
    let missing = stackIssues()[3].copy { $0.coverUrl = nil }
    try await install(.init(front: missing, behind: stack.behind), for: root, on: state, generation: 2)
    try await mount.settle { signals["4"] == .GridLarge && pictures.requests.withLock { $0.count >= 4 } }
    // A different front without a URL needs the root image, never the old issue.
    #expect(pictures.requests.withLock { $0.last?.imageURL } == "cover-2")
    try await install(.init(front: stackIssues()[3], behind: stack.behind), for: root, on: state, generation: 3)
    try await mount.settle { pictures.requests.withLock { $0.contains { $0.imageURL == "cover-4" } } }
    #expect(pictures.requests.withLock { $0.count } == 5)
  }

  @Test func reconnectRetriesOnlyMissingStackAndPileCoversOfThatSource() async throws {
    let root = try stackRoot(3)
    let state = screen([root])
    let issues = stackIssues(5)
    let stack = try #require(librarySeriesStack(issues: issues, progressByItemId: [:]))
    try await install(stack, for: root, on: state)
    let resolved = Mutex<ModelStringSet>(["2", "5"])
    var requests: [String: [LibraryCoverImageVariant]] = [:]
    state.coverURL = { item, _ in
      resolved.withLock { $0.contains(item.id) } ? item.coverUrl : nil
    }
    state.onCoverVisible = { item, variant in requests[item.id, default: []].append(variant) }
    let pictures = try StackPictures()
    let content = VStack {
      LibraryGridCoverCard(item: root, state: state).equatable()
      ForEach(issues.suffix(2), id: \.id) { issue in
        VisibleResolvedLibraryCover(item: issue, coverImageUrlProvider: state.coverURL,
          onCoverVisible: state.onCoverVisible, imageVariant: .GridLarge)
      }
    }.frame(width: 120).environment(\.libraryCoverImageLoader, pictures).appTheme(DesignTokens.graphite)
    let mount = ScreenTestMount(content.environment(\.libraryOnlineCoverSources, []))
    defer { mount.close() }
    try await mount.settle { requests.count == 5 && pictures.requests.withLock { $0.count >= 2 } }
    func connect(_ sources: Set<SourceType>) {
      mount.host.rootView = content.environment(\.libraryOnlineCoverSources, sources)
      mount.host.layoutSubtreeIfNeeded()
    }
    connect([.GRIMMORY])
    connect([.GRIMMORY, .KAVITA])
    try await mount.settle { requests["4"]?.count == 2 && requests["3"]?.count == 2 }
    #expect(requests == ["1": [.GridLarge, .GridLarge], "2": [.ShelfPreview],
      "3": [.ShelfPreview, .ShelfPreview], "4": [.GridLarge, .GridLarge], "5": [.GridLarge]])
    resolved.withLock {
      $0.insert("1")
      $0.insert("4")
    }
    connect([.KAVITA])
    connect([])
    connect([.KAVITA])
    try await mount.settle { requests["3"]?.count == 3 }
    #expect(requests["1"]?.count == 2 && requests["4"]?.count == 2)
    #expect(requests["2"]?.count == 1 && requests["5"]?.count == 1)
    let loads = pictures.requests.withLock { $0.map(\.imageURL) }
    #expect(loads.filter { $0 == "cover-2" }.count == 1)
    #expect(loads.filter { $0 == "cover-5" }.count == 1)
  }

  @Test func pendingFrontUsesSeriesFallbackOnlyOnAnEmptyTile() async throws {
    let pictures = try StackPictures()
    let state = LibraryCoverImageState()
    let red = try #require(pictures.pictures["cover-1"])
    let green = try #require(pictures.pictures["cover-2"])
    let orange = try #require(pictures.pictures["cover-4"])
    let fallback = LibraryCoverImageRequest(imageURL: "cover-2", variant: .GridLarge)
    try await state.load(identity: "root", request: .init(imageURL: "cover-1", variant: .GridLarge), loader: pictures)
    #expect(state.image === red)
    try await state.load(identity: "root", request: fallback, loader: pictures, waitingForFront: true)
    #expect(state.image === red)
    try await state.load(identity: "root", request: nil, loader: pictures, waitingForFront: true)
    #expect(state.image === red)
    try await state.load(identity: "root", request: .init(imageURL: "cover-4", variant: .GridLarge), loader: pictures)
    #expect(state.image === orange)
    try await state.load(identity: "other", request: fallback, loader: pictures, waitingForFront: true)
    #expect(state.image === green)
  }

  @Test func renderedJacketsFollowReadingAndLayoutDirections() async throws {
    let pictures = try StackPictures()
    let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/slice59-renders")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    for (name, count, known, manga, rtl) in [
      ("normal", 4, true, false, false), ("manga", 4, true, true, false),
      ("rtl", 4, true, false, true), ("rtl-manga", 4, true, true, true),
      ("single", 1, true, false, false), ("unknown", 4, false, false, false)
    ] {
      let root = try stackRoot(count).copy { $0.coverUrl = "cover-4" }
      let state = screen([root], manga: manga)
      if known {
        let issues = stackIssues(count)
        let stack = librarySeriesStack(issues: issues, progressByItemId: [:])
          ?? LibrarySeriesStack(front: issues[0], behind: [])
        try await install(stack, for: root, on: state)
      }
      let view = LibraryGridCoverCard(item: root, state: state)
        .frame(width: 140).padding(12)
        .environment(\.libraryCoverImageLoader, pictures)
        .environment(\.layoutDirection, rtl ? .rightToLeft : .leftToRight)
        .appTheme(DesignTokens.graphite)
      let image = try #require(ImageRenderer(content: view).cgImage)
      let bitmap = NSBitmapImageRep(cgImage: image)
      let data = try #require(bitmap.representation(using: .png, properties: [:]))
      try data.write(to: directory.appendingPathComponent("series-" + name + ".png"))
      var green = [Int](), blue = [Int]()
      for x in 0..<bitmap.pixelsWide {
        let color = try #require(bitmap.colorAt(x: x, y: 85)?.usingColorSpace(.deviceRGB))
        if color.greenComponent > 0.35 && color.redComponent < 0.2 && color.blueComponent < 0.2 { green.append(x) }
        if color.blueComponent > 0.35 && color.redComponent < 0.2 && color.greenComponent < 0.2 { blue.append(x) }
      }
      if known && count > 1 {
        let near = try #require(green.first, "\(name)")
        let far = try #require(blue.first, "\(name)")
        #expect((far < near) == (manga != rtl), "\(name)")
      } else {
        #expect(green.isEmpty && blue.isEmpty)
      }
      let front = try #require(bitmap.colorAt(x: 40, y: 45)?.usingColorSpace(.deviceRGB))
      #expect(front.redComponent > 0.7 && (known ? front.greenComponent < 0.2 : front.greenComponent > 0.3))
    }
  }
}
#endif
