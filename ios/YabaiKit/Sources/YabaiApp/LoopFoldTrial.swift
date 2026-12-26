#if DEBUG
import FeatureLibrary
import ImageIO
import SwiftUI
import YabaiUI
#if os(iOS)
import QuartzCore
#endif

struct LoopFoldTrial: View {
    private enum Way: String { case page, behind }
    @State private var way: Way
    @State private var marks: Bool
    @State private var books: [FoldBook] = []
    @Environment(\.displayScale) private var scale
    private let folder: URL?
    private let theme: AppTheme

    init?(arguments: [String]) {
        func argument(_ key: String) -> String? {
            guard let i = arguments.firstIndex(of: key) else { return nil }
            return arguments.dropFirst(i + 1).first
        }
        let requested = argument("-YabaiFoldTrial").flatMap(Way.init(rawValue:))
        #if !YABAI_FOLD_TRIAL
        guard requested != nil else { return nil }
        #endif
        _way = State(initialValue: requested ?? .page)
        _marks = State(initialValue: arguments.contains("-YabaiFoldMarks"))
        folder = argument("-YabaiPileGallery").map { URL(fileURLWithPath: $0, isDirectory: true) }
        switch argument("-YabaiPileTheme") {
        case "paper": theme = DesignTokens.paper
        case "highContrast": theme = DesignTokens.highContrast
        default: theme = DesignTokens.graphite
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let layout = FoldLayout(width: proxy.size.width,
                                    height: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom,
                                    status: proxy.safeAreaInsets.top)
            if !books.isEmpty {
                Run(way: $way, marks: $marks, layout: layout, books: books, bottom: proxy.safeAreaInsets.bottom)
                    .id(way)
                    .ignoresSafeArea()
            }
        }
        .appTheme(theme)
        .preferredColorScheme(.dark)
        .environment(\.layoutDirection, .leftToRight) // Recording targets use physical x coordinates.
        .task {
            guard books.isEmpty else { return }
            let loaded = await FoldBook.load(folder, scale: scale)
            if !Task.isCancelled { books = loaded }
        }
    }

    private struct Run: View {
        @Binding var way: Way
        @Binding var marks: Bool
        let layout: FoldLayout
        let books: [FoldBook]
        let bottom: CGFloat
        @State private var pile = AppCoverPileState(count: FoldBook.pileCount)
        @State private var frames = FoldFrames()
        @Environment(\.loopColors) private var colors

        var body: some View {
            let parts = FoldParts(layout: layout, books: books, pile: pile, marks: marks, colors: colors)
            Group {
                switch way {
                case .page: LoopFoldTrialPage(parts: parts)
                case .behind: LoopFoldTrialBehind(parts: parts)
                }
            }
            .onScrollPhaseChange { _, phase in
                if phase == .idle { frames.stop() }
                else if phase != .tracking { frames.start() }
            }
            .onDisappear { frames.stop() }
            .overlay(alignment: .bottom) {
                VStack(spacing: .zero) {
                    HStack(spacing: AppLayout.headingGap) {
                        AppSegmentedRow {
                            AppSegment("In the page", selected: way == .page) { way = .page }
                                .accessibilityIdentifier("fold-way-page")
                            AppSegment("Behind it", selected: way == .behind) { way = .behind }
                                .accessibilityIdentifier("fold-way-behind")
                        }
                        Text("Marks").loopText(LoopType.caption)
                        AppSwitch(checked: marks, label: "Marks") { marks = $0 }
                    }
                    Text(frames.result).loopText(LoopControlType.caption)
                        .foregroundStyle(colors.muted).accessibilityIdentifier("fold-late")
                }
                .padding(.horizontal, AppLayout.controlInset).padding(.vertical, AppLayout.smallGap)
                .padding(.bottom, bottom).background(colors.raised)
            }
        }
    }
}

@MainActor @Observable private final class FoldFrames: NSObject {
    private(set) var result = "Late frames 0 of 0"
    #if os(iOS)
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var last: CFTimeInterval?
    @ObservationIgnored private var interval: CFTimeInterval = 0
    @ObservationIgnored private var total = 0
    @ObservationIgnored private var late = 0

    @objc private func tick(_ link: CADisplayLink) {
        if let last, interval > 0 {
            total += 1
            if link.timestamp - last > interval * 1.5 { late += 1 }
        }
        last = link.timestamp
        interval = link.targetTimestamp - link.timestamp
    }
    #endif

    func start() {
        #if os(iOS)
        guard link == nil else { return }
        last = nil
        total = 0
        late = 0
        let driver = CADisplayLink(target: self, selector: #selector(tick(_:)))
        driver.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 120, preferred: 120)
        driver.add(to: .main, forMode: .common)
        link = driver
        #endif
    }

    func stop() {
        #if os(iOS)
        guard let link else { return }
        link.invalidate()
        self.link = nil
        result = "Late frames \(late) of \(total)"
        #endif
    }
}

struct FoldLayout: Sendable {
    let width, height, status: CGFloat
    var header: CGFloat { min(540, max(420, (height * 0.57).rounded())) }
    var bar: CGFloat { status + 59 }
    var range: CGFloat { header - bar }
    var cell: CGFloat { max(1, (width - 2 * (AppLayout.gutter + AppLayout.gridGap)) / 3) }
    var cover: CGSize { CGSize(width: 160, height: 240) }

    func progress(_ scroll: CGFloat) -> CGFloat { min(1, max(0, scroll / range)) }

    // LibraryFoldMetrics.coverAt, relative to the centre of a header-sized layer.
    func coverAt(_ p: CGFloat) -> (x: CGFloat, y: CGFloat, scale: CGFloat) {
        func ramp(_ t: CGFloat) -> CGFloat { t * t * (3 - 2 * t) }
        let rise = ramp(max(0, (p - 0.1) / 0.9))
        let size = cover.width + (34 - cover.width) * ramp(p)
        let left = (width - cover.width) / 2
        let x = left + (20 - left) * rise + size / 2
        let y = status + 65 + (2 - 65) * rise + size * 0.75
        return (x - width / 2, y - header / 2, size / cover.width)
    }
}

// Both drivers place the same layers in viewport coordinates. Only the page adds a pin.
enum FoldLayer: Sendable {
    case field, tools, words, title, pile, centre(Float), edge, bar

    func pose(_ layout: FoldLayout, _ scroll: CGFloat) -> (x: CGFloat, y: CGFloat, scale: CGFloat, alpha: Double) {
        let p = layout.progress(scroll)
        switch self {
        case .field: return (0, 0, 1, 1)
        case .tools, .words: return (0, 0, 1, max(0, 1 - 3 * Double(p)))
        case .title: return (0, 0, 1, max(0, 3 * Double(p) - 2))
        case .pile:
            let at = layout.coverAt(p)
            return (at.x, at.y, at.scale, 1)
        case .centre(let lean):
            let at = layout.coverAt(p)
            // The nearest book is at most half a step away (the first branch of pileOffset).
            let t = min(1, p * 2)
            let aside = -CGFloat(lean) * 1.06 * (1 - 2 * abs(CGFloat(lean)) * t * t * (3 - 2 * t))
            return (at.x + aside * layout.cover.width * at.scale, at.y, 1, 1)
        case .edge:
            let edge = layout.bar + (1 - p) * layout.range
            return (0, scroll < 0 || scroll > layout.range ? layout.header - scroll : edge, 1, 1)
        case .bar: return (0, 0, 1, scroll >= layout.range ? 1 : 0)
        }
    }
}

struct FoldSnap: ScrollTargetBehavior {
    let range: CGFloat
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let y = target.rect.minY
        guard y > 0, y < range else { return }
        let velocity = context.velocity.dy
        let up = abs(velocity) > 120 ? velocity > 0 : y > range * 0.42
        target.rect.origin.y = up ? range : 0
    }
}

// Observe horizontal turns here, without rebuilding the scrolling content for every turn frame.
struct FoldCentre<Content: View>: View {
    let pile: AppCoverPileState
    let content: (FoldLayer) -> Content
    var body: some View { content(.centre(pile.lean)) }
}

enum FoldMark {
    static var list: some View { strip(1, 0, 1, 16, 4) }
    static var edge: some View { strip(0, 1, 1, 16, 4).offset(x: 16) }
    static var centre: some View { strip(1, 1, 0, 12, 12) }

    private static func strip(_ r: Double, _ g: Double, _ b: Double, _ w: CGFloat, _ h: CGFloat) -> some View {
        Rectangle().fill(AppRGBA(red: r, green: g, blue: b, alpha: 1).color, style: FillStyle(antialiased: false))
            .frame(width: w, height: h).allowsHitTesting(false).accessibilityHidden(true)
    }
}

@MainActor struct FoldParts {
    let layout: FoldLayout
    let books: [FoldBook]
    let pile: AppCoverPileState
    let marks: Bool
    let colors: LoopColors
    private var front: FoldBook { books[pile.front] }
    private var percent: String { "\(42 + pile.front * 4)%" }

    var field: some View {
        LoopCoverField(state: pile, tones: books.prefix(FoldBook.pileCount).map(\.tones))
            .frame(height: layout.height)
            .frame(height: layout.header, alignment: .top)
            .overlay(alignment: .topTrailing) {
                HStack(spacing: AppLayout.gutter) {
                    AppIcon(.Search)
                    AppIcon(.Download)
                    AppIcon(.MoreHoriz)
                }
                .foregroundStyle(colors.coverInk).padding(.trailing, AppLayout.gutter)
                .frame(height: layout.bar - layout.status).padding(.top, layout.status)
            }
    }

    var window: some View {
        Rectangle().opacity(.zero).frame(height: layout.header)
            .appCoverPileSwipe(pile, coverWidth: layout.cover.width)
            .appCoverPileAccessibility(pile) { books[$0].title }
            .accessibilityLabel("Continue reading").accessibilityIdentifier("fold-window")
    }

    func covers(gathered: @escaping () -> Float) -> some View {
        AppCoverPile(state: pile, count: FoldBook.pileCount, coverSize: layout.cover, gathered: gathered,
                     shape: { AppCoverShape(comic: books[$0].comic) }) { index in
            books[index].art(books[index].image)
        }
        .frame(height: layout.header)
    }

    var words: some View {
        VStack(spacing: .zero) {
            Text(front.title).loopText(LoopType.compactTitle).foregroundStyle(colors.coverInk)
            Text(front.author).loopText(LoopType.sourceDescription)
            Text("\(percent)  ·  Page 128  ·  2 h left").loopText(LoopControlType.caption)
                .padding(.top, AppLayout.smallGap)
        }
        .lineLimit(1).foregroundStyle(colors.coverSecondInk)
        .padding(.horizontal, AppLayout.sectionGap)
        .frame(height: layout.header, alignment: .top)
        .offset(y: min(layout.status + 65 + layout.cover.height + 15, layout.header - 80))
    }

    func tools(compact: Bool) -> some View {
        HStack(spacing: AppLayout.gutter) {
            if compact {
                VStack(alignment: .leading, spacing: .zero) {
                    Text(front.title).loopText(LoopType.readerTitle)
                    Text(percent).loopText(LoopControlType.caption).foregroundStyle(colors.coverSecondInk)
                }.padding(.leading, AppLayout.iconTouchSize)
            } else {
                Text("Harbour Press").loopText(LoopType.action)
            }
            Spacer(minLength: AppLayout.icon * 3 + AppLayout.gutter * 2)
        }
        .lineLimit(1).foregroundStyle(colors.coverInk)
        .padding(.horizontal, AppLayout.gutter)
        .frame(height: layout.bar - layout.status).padding(.top, layout.status)
        .frame(height: layout.header, alignment: .top)
    }

    var list: some View {
        FoldList(layout: layout, books: books, marks: marks)
    }
}

private struct FoldList: View {
    let layout: FoldLayout
    let books: [FoldBook]
    let marks: Bool
    @Environment(\.loopColors) private var colors
    @State private var cache = FoldCache()

    var body: some View {
        let radius = DesignTokens.Radius.radiusSheet
        let shape = UnevenRoundedRectangle(topLeadingRadius: radius, topTrailingRadius: radius)
        VStack(spacing: .zero) {
            HStack(spacing: AppLayout.headingGap) {
                Text("All books").loopText(LoopType.section)
                Text("500").loopText(LoopType.caption).foregroundStyle(colors.muted)
                Spacer()
                AppIcon(.FilterList)
                AppIcon(.SwapVert)
            }
            .padding(.horizontal, AppLayout.gutter).frame(height: AppLayout.rowHeight)
            .background(colors.background, in: shape)
            .overlay { shape.strokeBorder(colors.hair, lineWidth: AppLayout.hairline) }
            .overlay(alignment: .topLeading) { if marks { FoldMark.list } }
            .accessibilityElement(children: .ignore).accessibilityLabel("All books")
            .accessibilityIdentifier("fold-heading")
            .accessibilityValue(String(Int(layout.range.rounded())))

            LazyVStack(alignment: .leading, spacing: AppLayout.gridGap) {
                ForEach(0..<167, id: \.self) { row in
                    HStack(spacing: AppLayout.gridGap) {
                        ForEach((row * 3)..<min(500, row * 3 + 3), id: \.self) { i in
                            FoldCell(index: i, book: books[i % books.count], width: layout.cell, cache: cache,
                                     limit: 9 * Int(ceil(layout.height / (layout.cell * 1.5 + AppLayout.rowHeight))))
                        }
                    }
                }
            }
            .padding(.horizontal, AppLayout.gutter).padding(.bottom, layout.bar)
            .background(colors.background)
        }
    }
}

// A different cache key for each cell, even when two books have the same jacket.
@MainActor private final class FoldCache {
    var images: [Int: CGImage] = [:]
    private var order: [Int] = []

    func keep(_ image: CGImage, at index: Int, limit: Int) {
        order.removeAll { $0 == index }
        order.append(index)
        images[index] = image
        while order.count > max(1, limit) { images.removeValue(forKey: order.removeFirst()) }
    }
}

private struct FoldCell: View {
    let index: Int
    let book: FoldBook
    let width: CGFloat
    let cache: FoldCache
    let limit: Int
    @Environment(\.displayScale) private var scale
    @Environment(\.loopColors) private var colors
    @State private var image: CGImage?
    @State private var tapped = false

    var body: some View {
        VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
            book.art(image).frame(width: width, height: width * 1.5)
                .modifier(LoopJacket(comic: book.comic)).padding(.bottom, AppLayout.smallGap)
            Text(book.title).loopText(LoopType.caption)
            Text(book.author).loopText(LoopControlType.caption).foregroundStyle(colors.muted)
        }
        .frame(width: width, alignment: .leading).lineLimit(1)
        .contentShape(Rectangle()).onTapGesture { tapped.toggle() }
        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("fold-book-\(index)").accessibilityLabel(book.title)
        .accessibilityValue(tapped ? "tapped" : image == nil ? "loading" : "ready")
        .task(id: width) {
            if let hit = cache.images[index] { image = hit; return }
            guard let decoded = await book.decode(width * scale), !Task.isCancelled else { return }
            cache.keep(decoded, at: index, limit: limit)
            image = decoded
        }
        .onDisappear { image = nil }
    }
}

struct FoldBook: Sendable {
    static let pileCount = 12
    let title, author: String
    let comic: Bool
    let image: CGImage?
    let tones: LoopCoverTones
    private let source: Source

    private enum Source: Sendable {
        case file(URL)
        case drawn(Data)

        func thumbnail(_ width: CGFloat) -> CGImage? {
            let input: CGImageSource?
            switch self {
            case .file(let url): input = CGImageSourceCreateWithURL(url as CFURL, nil)
            case .drawn(let data): input = CGImageSourceCreateWithData(data as CFData, nil)
            }
            guard let input else { return nil }
            return CGImageSourceCreateThumbnailAtIndex(input, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: ceil(width * 1.5),
            ] as CFDictionary)
        }
    }

    @concurrent static func load(_ folder: URL?, scale: CGFloat) async -> [Self] {
        var result: [Self] = []
        for (i, entry) in foldTitles.enumerated() {
            if Task.isCancelled { return [] }
            let url = folder?.appendingPathComponent("loop-\(entry.0).jpg")
            let source: Source
            if let url, FileManager.default.fileExists(atPath: url.path) { source = .file(url) }
            else { source = .drawn(draw(i)) }
            let image = i < pileCount ? source.thumbnail(160 * scale) : nil
            result.append(Self(title: entry.1, author: entry.2, comic: entry.0.hasPrefix("c"), image: image,
                               tones: loopCoverTones(image.flatMap(swatches)), source: source))
        }
        return result
    }

    @concurrent func decode(_ width: CGFloat) async -> CGImage? {
        Task.isCancelled ? nil : source.thumbnail(width)
    }

    @MainActor func art(_ picture: CGImage?) -> some View {
        GeometryReader { proxy in
            if let picture {
                Image(decorative: picture, scale: 1).resizable().scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height).clipped()
                    .overlay { if !comic { Rectangle().opacity(.zero).coverSpine() } }
            } else {
                Rectangle().fill(tones.deep.color)
            }
        }
    }

    // Encode once so a phone without the folder pays the same per-cell JPEG decode cost.
    private static func draw(_ index: Int) -> Data {
        let data = NSMutableData()
        guard let ctx = CGContext(data: nil, width: 480, height: 720, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
              let jpeg = CGImageDestinationCreateWithData(data, "public.jpeg" as CFString, 1, nil) else { return Data() }
        func ink(_ angle: Int, _ light: Float) {
            let rgb = UInt32(bitPattern: Hsl(h: Float(index * 137 + angle), s: 0.6, l: light).toArgb())
            ctx.setFillColor(red: CGFloat(rgb >> 16 & 255) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
                             blue: CGFloat(rgb & 255) / 255, alpha: 1)
        }
        ink(0, 0.23)
        ctx.fill(CGRect(x: 0, y: 0, width: 480, height: 720))
        ink(48, 0.76)
        ctx.fillEllipse(in: CGRect(x: 24 + index % 4 * 48, y: 180 + index % 3 * 50, width: 300, height: 300))
        for band in 0..<8 {
            ink(-band * 5, 0.42 - Float(band) * 0.035)
            ctx.fillEllipse(in: CGRect(x: -220 + band * 24, y: -280 - band * 31, width: 850, height: 600))
        }
        guard let picture = ctx.makeImage() else { return Data() }
        CGImageDestinationAddImage(jpeg, picture, nil)
        return CGImageDestinationFinalize(jpeg) ? data as Data : Data()
    }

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
}

// The gallery keeps its catalogue file-private. Keep the same order and loop-<id>.jpg names.
private let foldTitles = [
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
#endif
