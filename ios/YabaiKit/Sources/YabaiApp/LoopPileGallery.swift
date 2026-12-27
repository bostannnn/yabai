#if DEBUG
import CoreModel
import FeatureLibrary
import ImageIO
import SwiftUI
import YabaiUI

/// A self-contained phone scene. No catalogue, credentials, or startup tasks.
struct LoopPileGallery: View {
    private let scene: String
    let foldState: GalleryFoldState
    let theme: AppTheme
    fileprivate let books: [GalleryBook]
    @State private var pile: AppCoverPileState

    init?(arguments: [String]) {
        func argument(_ key: String) -> String? {
            guard let index = arguments.firstIndex(of: key) else { return nil }
            return arguments.dropFirst(index + 1).first
        }
        guard let folder = argument("-YabaiPileGallery") else { return nil }
        scene = argument("-YabaiPileScene") ?? "rest"
        foldState = argument("-YabaiFoldState").flatMap(GalleryFoldState.init(rawValue:)) ?? .open
        switch argument("-YabaiPileTheme") {
        case "paper": theme = DesignTokens.paper
        case "highContrast": theme = DesignTokens.highContrast
        default: theme = DesignTokens.graphite
        }
        let directory = URL(fileURLWithPath: folder, isDirectory: true)
        books = galleryTitles.map { GalleryBook($0, directory: directory) }
        let state = AppCoverPileState(count: books.count)
        if let position = argument("-YabaiPilePosition").flatMap(Float.init), position.isFinite {
            state.take()
            state.pull(position)
        }
        _pile = State(initialValue: state)
    }

    var body: some View {
        if scene == "library" {
            GalleryLibrary(gallery: self)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .appTheme(theme).preferredColorScheme(.dark)
        } else {
            GalleryScene(scene: scene, books: books, pile: pile)
                .appTheme(theme)
                .preferredColorScheme(scene == "rest" || scene == "scroll" ? .dark : nil)
                .ignoresSafeArea()
        }
    }

    var libraryArt: LibraryPileArt {
        let byID = Dictionary(uniqueKeysWithValues: books.map { (textKey($0.id), $0) })
        return LibraryPileArt(picture: { item in AnyView(byID[textKey(item.id)]?.art) },
                            tones: { item in byID[textKey(item.id)]?.tones ?? loopCoverTones(nil) })
    }

    func libraryPage(size: CGSize, status: CGFloat, scale: Float) -> LibraryFoldPage {
        foldState.page(books: books, size: size, status: status, scale: scale)
    }
}

fileprivate struct GalleryBook: Identifiable {
    let id, title, author: String
    let image: Image?
    let tones: LoopCoverTones
    var comic: Bool { id.hasPrefix("c") }
    var shape: AppCoverShape { AppCoverShape(comic: comic) }

    init(_ entry: (String, String, String), directory: URL) {
        (id, title, author) = entry
        let url = directory.appendingPathComponent("loop-\(entry.0).jpg")
        guard FileManager.default.fileExists(atPath: url.path),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let picture = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            image = nil
            tones = loopCoverTones(nil)
            return
        }
        image = Image(decorative: picture, scale: 1)
        tones = loopCoverTones(Self.swatches(picture))
    }

    // The Android gallery resizes the entire JPEG to 60 × 90, regardless of aspect ratio.
    private static func swatches(_ picture: CGImage) -> AppCoverSwatches? {
        let w = 60, h = 90
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: space, bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue |
                                        CGImageAlphaInfo.premultipliedFirst.rawValue) else { return nil }
        context.interpolationQuality = .medium
        context.draw(picture, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let data = context.data else { return nil }
        return withExtendedLifetime(context) {
            coverSwatches(Array(UnsafeBufferPointer(start: data.assumingMemoryBound(to: Int32.self), count: w * h)))
        }
    }

    @MainActor var art: some View {
        GeometryReader { proxy in
            Group {
                if let image { image.resizable().scaledToFill() }
                else { Rectangle().fill(.gray) }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
            .overlay {
                if !comic { Rectangle().opacity(.zero).coverSpine() }
            }
        }
    }
}

private struct GalleryScene: View {
    @Environment(\.loopColors) private var colors
    let scene: String
    let books: [GalleryBook]
    let pile: AppCoverPileState
    private let cover = CGSize(width: 160, height: 240)

    var body: some View {
        ZStack(alignment: .top) {
            colors.background
            switch scene {
            case "covers": covers.accessibilityElement(children: .contain).accessibilityIdentifier("pile-covers")
            case "issues": issues.accessibilityElement(children: .contain).accessibilityIdentifier("pile-issues")
            case "scroll":
                ScrollView {
                    VStack(spacing: .zero) {
                        header
                        ForEach(books) { book in
                            Text(book.title).loopText(LoopType.body)
                                .frame(maxWidth: .infinity, minHeight: AppLayout.rowHeight, alignment: .leading)
                                .padding(.horizontal, AppLayout.gutter)
                                .accessibilityIdentifier("pile-row-\(book.id)")
                        }
                    }
                }
            default: header
            }
        }
    }

    private var header: some View {
        ZStack(alignment: .top) {
            LoopCoverField(state: pile, tones: books.map(\.tones))
            AppCoverPile(state: pile, count: books.count, coverSize: cover, shape: { books[$0].shape }) { index in
                books[index].art
            }.offset(y: 112)
            if books.indices.contains(pile.front) {
                let book = books[pile.front]
                VStack(spacing: .zero) {
                    Text(book.title)
                        .loopText(AppMaterialTypography.displaySmall.adjusted(size: 27, lineHeight: 34))
                        .tracking(0.085)
                        .foregroundStyle(colors.coverInk)
                    Text(book.author)
                        .loopText(LoopType.body.adjusted(size: 15, lineHeight: 21, weight: AppWeight.caption))
                        .foregroundStyle(colors.coverSecondInk)
                }
                .lineLimit(1).padding(.horizontal, AppLayout.sectionGap).offset(y: 367)
            }
        }
        .frame(height: 480).clipped()
        .appCoverPileSwipe(pile, coverWidth: cover.width)
        .appCoverPileAccessibility(pile) { books[$0].title }
        .accessibilityLabel("Continue reading")
        .accessibilityIdentifier("pile-window")
    }

    private var covers: some View {
        GeometryReader { proxy in
            let width = proxy.size.width / 4
            let height = proxy.size.height / 6
            let artWidth = (width - AppLayout.headingGap * 2) * 0.62
            VStack(spacing: .zero) {
                ForEach(0..<6, id: \.self) { row in
                    HStack(spacing: .zero) {
                        ForEach(books.dropFirst(row * 4).prefix(4)) { book in
                            LoopCoverField(tones: book.tones)
                                .frame(width: width, height: height)
                                .overlay {
                                    VStack(spacing: .zero) {
                                        book.art.frame(width: artWidth, height: artWidth * 1.5)
                                            .modifier(LoopJacket(comic: book.comic))
                                        Text(book.title)
                                            .loopText(LoopType.action.adjusted(size: 10, lineHeight: 12))
                                            .foregroundStyle(colors.coverInk).padding(.top, AppLayout.countGap)
                                        Text(book.author)
                                            .loopText(LoopType.body.adjusted(size: 9, lineHeight: 11))
                                            .foregroundStyle(colors.coverSecondInk)
                                    }.lineLimit(1).padding(AppLayout.headingGap)
                                }
                        }
                    }
                }
            }
        }
    }

    private var issues: some View {
        let comics = books.filter(\.comic)
        return VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
            if let next = comics.first {
                let images = comics.dropFirst().prefix(2).map(\.image)
                stacks(next, images, width: 163, step: .wide)
                stacks(next, images, width: 96, step: .close)
            }
        }
        .padding(.top, AppLayout.sectionGap + AppLayout.headingGap)
        .padding(AppLayout.sectionGap)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stacks(_ next: GalleryBook, _ images: [Image?], width: CGFloat, step: ComicPileStep) -> some View {
        let labels = ["The next issues", "One has arrived", "Loading"]
        return HStack(alignment: .top, spacing: AppLayout.gridGap) {
            ForEach(0..<(step == .wide ? 2 : 3), id: \.self) { index in
                VStack(alignment: .leading, spacing: AppLayout.headingGap) {
                    next.art.modifier(LoopJacket(comic: true))
                        .comicPile(step: step, issues: Array(images.prefix(2 - index)))
                        .padding(.trailing, step.aside + step.aside)
                        .padding(.bottom, step.down + step.down)
                        .frame(width: width, height: width * 1.5)
                    Text(labels[index]).loopText(LoopControlType.caption).foregroundStyle(colors.muted)
                }
            }
        }
    }
}

private let galleryTitles = [
    ("5", "Glass Meridian", "J. R. Okafor"),
    ("3", "The Salt Orchard", "Ines Marlow"),
    ("20", "How to Lose a Moon", "Dee Calloway"),
    ("4", "Дом у реки", "Илья Горский"),
    ("9", "A Field Guide to Fog", "Mae Blake"),
    ("c1", "Neon Ronin", "Issue 4 of 12"),
    ("17", "Brass Equator", "J. R. Okafor"),
    ("23", "A Parliament of Ravens", "Pip Hallow"),
    ("30", "Nine Rooms in the Dark", "Liv Reed"),
    ("8", "Quiet Engines", "Neil Voss"),
    ("7", "Paper Cranes", "Hana Moriya"),
    ("c2", "Neon Ronin", "Issue 5 of 12"),
    ("18", "Small Weather", "Tomas Reyes"),
    ("24", "Low Tide Kitchen", "Marguerite Sol"),
    ("28", "Winter Arithmetic", "Sabine Kroll"),
    ("22", "Тихий сад", "Анна Левицкая"),
    ("32", "The Slow Machine", "Neil Voss"),
    ("c3", "Neon Ronin", "Issue 6 of 12"),
    ("13", "Saltwater Psalms", "Rae Moore"),
    ("29", "The Honey Thieves", "Abel Quist"),
    ("grey", "Untitled", "Grey"),
    ("black", "Untitled", "Black"),
    ("white", "Untitled", "White"),
    ("c4", "Blood Moon Rising", "Issue 7 of 18"),
]

enum GalleryFoldState: String, CaseIterable {
    case open, half, up, held, two, one, none, loading, unread, issues, manyIssues, order, longTitle, pulled

    var pull: CGFloat { self == .pulled ? 60 : 0 }

    @MainActor fileprivate func page(books: [GalleryBook], size: CGSize, status: CGFloat, scale: Float) -> LibraryFoldPage {
        let page = LibraryFoldPage()
        let count = switch self {
        case .one: 1
        case .two: 2
        case .none, .loading: 0
        default: libraryPileMost
        }
        var entries = Array(books.prefix(count))
        if self == .issues || self == .manyIssues, let comic = entries.firstIndex(where: \.comic) {
            entries.swapAt(0, comic)
        }
        let pile: [LibraryPileBook] = entries.enumerated().map { index, book in
            let first = index == 0
            let title = first && self == .longTitle
                ? "Glass Meridian and the Last Cartographers of the Southern Ocean" : book.title
            let item = ReadableItem(id: book.id, sourceType: .LOCAL, libraryId: "gallery", title: title,
                format: book.comic ? .CBZ : .EPUB,
                bookMetadata: book.comic ? nil : BookMetadata(authors: [book.author]),
                comicMetadata: book.comic ? ComicMetadata(series: title, issueNumber: book.id == "c1" ? "4" : "5") : nil)
            let pages = book.comic ? 36 : 200
            let current = book.comic ? 12 : 66 + index * 6
            let progress = first && (self == .unread || self == .order) ? nil :
                ItemProgressSummary(label: "Resume", fraction: Float(current) / Float(pages),
                                    currentPage: current, pageCount: pages)
            let issues = first && self == .manyIssues ? 30 : 12
            let issue = book.id == "c1" ? 3 : 4
            let parts: [Float] = (0..<issues).map { $0 < issue ? 1 : 0 }
            let series = book.comic ? LibraryPileSeries(read: parts, index: issue) : nil
            let entry = LibraryPileEntry(item: item, progress: progress, lastReadAtEpochMillis: 0, series: series)
            let order = first && self == .order ? LibraryReadingOrderCard(item: item, progress: nil,
                overline: "Next in Orbit · 2 of 5", readLabel: "Read next", thenLine: "Then The Salt Orchard",
                onRead: {}, onOpenList: {}) : nil
            return LibraryPileBook(entry: entry, pageCount: pages, timeLeftMillis: book.comic ? nil : 5_700_000, order: order)
        }
        page.update(LibraryPile(books: pile, isLoading: self == .loading))
        page.measure(size: size, statusBar: status, fontScale: scale)
        page.fold.held = self == .held
        page.fold.move(to: initialOffset(page.fold.range) - pull)
        return page
    }

    func initialOffset(_ range: CGFloat) -> CGFloat {
        switch self {
        case .up, .held: range
        case .half: range / 2
        default: 0
        }
    }
}

private struct GalleryLibrary: View {
    @LibraryFoldFontScale private var scale
    let gallery: LoopPileGallery

    private struct Window: Hashable {
        let size: CGSize
        let status: CGFloat
        let scale: Float
    }

    var body: some View {
        GeometryReader { proxy in
            let window = Window(size: CGSize(width: proxy.size.width,
                height: proxy.size.height + proxy.safeAreaInsets.bottom), status: proxy.safeAreaInsets.top, scale: scale)
            GalleryFold(gallery: gallery, size: window.size, status: window.status, scale: window.scale)
                .id(window)
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

private struct GalleryFold: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var page: LibraryFoldPage
    @State private var touch = LibraryPileTouch()
    @State private var shown = false
    let state: GalleryFoldState
    let books: [GalleryBook]
    let size: CGSize
    let art: LibraryPileArt

    init(gallery: LoopPileGallery, size: CGSize, status: CGFloat, scale: Float) {
        state = gallery.foldState
        books = gallery.books
        self.size = size
        _page = State(initialValue: gallery.libraryPage(size: size, status: status, scale: scale))
        art = gallery.libraryArt
    }

    var body: some View {
        ZStack(alignment: .top) {
            LibraryPileLayer(page: page, touch: touch, art: art)
            list.padding(.top, libraryFoldBar)
            LibraryFoldBar(page: page)
            tools
        }
        .onChange(of: reduced, initial: true) { _, value in page.fold.reduceMotion = value }
    }

    private var tools: some View {
        HStack(spacing: .zero) {
            Text("Harbour Press").loopText(LoopControlType.heading)
                .lineLimit(1).minimumScaleFactor(0.5).libraryFoldName(page.fold)
            Spacer(minLength: AppLayout.smallGap)
            if page.books.count > 1 {
                LibraryPileCommand(icon: .PileN, label: "In progress", count: page.books.count, selected: shown) { shown.toggle() }
                    .libraryFoldName(page.fold)
                    .fixedSize().padding(.trailing, AppLayout.smallGap)
            }
            AppIconButton(.Download, label: "Downloads") {}.modifier(ReadingAction())
            AppIconButton(.MoreHoriz, label: "More") {}.modifier(ReadingAction())
        }
        .environment(\.loopOverReadingArt, true)
        .foregroundStyle(colors.coverInk)
        .padding(.horizontal, AppLayout.inset)
        .frame(height: libraryFoldBar)
    }

    private var list: some View {
        let range = page.fold.range
        let gap = AppLayout.gridGap
        let heading = AppLayout.rowHeight + AppLayout.gridGap - AppLayout.actionGap
        let rows = 2 * books.count
        let height = range + state.pull + heading + CGFloat(rows) * (AppLayout.rowHeight + gap)
        // Set the initial picture in the first layout pass, without a scroll command.
        let anchor = state.initialOffset(range) / max(1, height - (size.height - libraryFoldBar))
        return ScrollView {
            LazyVStack(spacing: gap, pinnedViews: [.sectionHeaders]) {
                LibraryPileWindow(page: page, touch: touch, gap: gap, art: art)
                    .padding(.top, state.pull)
                Section {
                    // Give the initial anchor a known extent, even before the last row is visible.
                    VStack(spacing: gap) {
                        ForEach(0..<2, id: \.self) { _ in
                            ForEach(books) { book in
                                Text(book.title).loopText(LoopType.body).lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .frame(height: AppLayout.rowHeight)
                                    .padding(.horizontal, AppLayout.gutter)
                            }
                        }
                    }
                } header: {
                    LibraryFoldHeading {
                        Text(shown ? "In progress" : "All titles").loopText(LoopControlType.heading)
                            .frame(height: AppLayout.rowHeight)
                    }
                }
            }
            .frame(height: height, alignment: .top)
            .libraryFoldGround(range: range + state.pull)
        }
        .defaultScrollAnchor(UnitPoint(x: 0, y: anchor), for: .initialOffset)
        .scrollTargetBehavior(LibraryFoldSnap(fold: page.fold))
        .refreshable { await Task.yield() }
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
            page.fold.move(to: y - state.pull)
        }
        .accessibilityIdentifier("fold-list")
    }
}
#endif
