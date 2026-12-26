#if DEBUG
import FeatureLibrary
import ImageIO
import SwiftUI
import YabaiUI

/// A self-contained phone scene. No catalogue, credentials, or startup tasks.
struct LoopPileGallery: View {
    private let scene: String
    private let theme: AppTheme
    private let books: [GalleryBook]
    @State private var pile: AppCoverPileState

    init?(arguments: [String]) {
        func argument(_ key: String) -> String? {
            guard let index = arguments.firstIndex(of: key) else { return nil }
            return arguments.dropFirst(index + 1).first
        }
        guard let folder = argument("-YabaiPileGallery") else { return nil }
        scene = argument("-YabaiPileScene") ?? "rest"
        switch argument("-YabaiPileTheme") {
        case "paper": theme = DesignTokens.paper
        case "highContrast": theme = DesignTokens.highContrast
        default: theme = DesignTokens.graphite
        }
        let directory = URL(fileURLWithPath: folder, isDirectory: true)
        books = galleryTitles.map { GalleryBook($0, directory: directory) }
        let state = AppCoverPileState(count: books.count)
        if let position = argument("-YabaiPilePosition").flatMap(Float.init), position.isFinite {
            state.drag(position)
        }
        _pile = State(initialValue: state)
    }

    var body: some View {
        GalleryScene(scene: scene, books: books, pile: pile)
            .appTheme(theme)
            .preferredColorScheme(scene == "rest" || scene == "scroll" ? .dark : nil)
            .ignoresSafeArea()
    }
}

private struct GalleryBook: Identifiable {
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
#endif
