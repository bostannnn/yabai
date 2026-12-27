import CoreModel
import SwiftUI
import YabaiUI

public struct LibraryCover: View {
  @Environment(\.libraryCoverImageLoader) private var loader
  @Environment(\.libraryCoverAsPrinted) private var asPrinted
  @Environment(\.displayScale) private var scale
  @Environment(\.appTheme) private var theme
  @State private var state = LibraryCoverImageState()
  let item: ReadableItem
  let url: String?
  let isDownloaded: Bool
  let isRead: Bool
  let fadeRead: Bool
  let showReadBadge: Bool
  let pile: Bool
  let pileToStart: Bool
  let countOnCover: String?
  let behindURLs: [String?]
  let waitingForFront: Bool
  let jacketID: String
  let variant: LibraryCoverImageVariant
  let progress: Float?
  let rating: LibraryRatingBadgeState?
  let selection: Bool?
  let emptyContent: (() -> AnyView)?
  let bottomInset: CGFloat
  public init(
    item: ReadableItem, coverURL: String?, isDownloaded: Bool = false, isRead: Bool = false,
    fadeRead: Bool = false, showReadBadge: Bool = true, pile: Bool = false,
    imageVariant: LibraryCoverImageVariant = .Grid, progress: Float? = nil,
    rating: LibraryRatingBadgeState? = nil, selection: Bool? = nil,
    countOnCover: String? = nil, pileToStart: Bool = false, behindURLs: [String?] = [],
    waitingForFront: Bool = false, jacketID: String? = nil,
    downloadBadgeBottomInset: CGFloat = 0, emptyCoverContent: (() -> AnyView)? = nil
  ) {
    self.item = item
    url = coverURL
    self.isDownloaded = isDownloaded
    self.isRead = isRead
    self.fadeRead = fadeRead
    self.showReadBadge = showReadBadge
    self.pile = pile
    self.pileToStart = pileToStart
    self.countOnCover = countOnCover
    self.behindURLs = behindURLs
    self.waitingForFront = waitingForFront
    self.jacketID = jacketID ?? item.id
    variant = imageVariant
    self.progress = progress
    self.rating = rating
    self.selection = selection
    bottomInset = downloadBadgeBottomInset
    emptyContent = emptyCoverContent
  }
  public init(item: ReadableItem) { self.init(item: item, coverURL: item.coverUrl) }
  private var request: LibraryCoverImageRequest? {
    url.flatMap(nonblank).map { .init(imageURL: $0, variant: variant, density: Float(scale)) }
  }
  public var body: some View {
    GeometryReader { proxy in
      let piled = pile && item.isComic
      let available = CGSize(
        width: max(0, proxy.size.width - (piled ? AppCoverShape.pileDepth : 0)),
        height: max(0, proxy.size.height - (piled ? AppCoverShape.pileDepth : 0)))
      let printed = asPrinted && (request != nil || waitingForFront) && state.matches(jacketID) ? state.aspect : nil
      let size =
        printed.map { ratio in
          CGSize(
            width: min(available.width, available.height * CGFloat(ratio)),
            height: min(available.height, available.width / CGFloat(ratio)))
        } ?? available
      Group {
        if piled {
          face.modifier(SeriesJackets(urls: behindURLs, size: size, towardStart: pileToStart))
        } else { face }
      }.frame(width: size.width, height: size.height)
        .frame(
          width: proxy.size.width - (piled ? AppCoverShape.pileDepth : 0), height: available.height,
          alignment: .bottom)
        .offset(x: piled && pileToStart ? AppCoverShape.pileDepth : 0)
    }.task(latest: CoverLoadKey(identity: textKey(jacketID), request: request, waiting: waitingForFront,
                                 missing: request == nil ? item.coverUrl.map(textKey) : nil)) {
      try? await state.load(identity: jacketID, artwork: item.coverUrl, request: request, loader: loader,
                            waitingForFront: waitingForFront)
    }
  }
  private var face: some View {
    ZStack {
      theme.colors[.surfaceRaised].color
      Group {
        artwork.coverSpine(comic: item.isComic)
      }.opacity(fadeRead && isRead ? 0.42 : 1)
      if let progress {
        VStack {
          Spacer(minLength: .zero)
          LibraryCoverProgressBar(fraction: progress)
        }
      }
    }.modifier(marks)
  }
  private var marks: LoopJacketMarks {
    LoopJacketMarks(
      comic: item.isComic, downloaded: isDownloaded && item.sourceType != .LOCAL, finished: isRead && showReadBadge,
      rating: rating.map { .rating($0.label, description: $0.contentDescription) },
      selection: selection, seriesCount: countOnCover)
  }
  @ViewBuilder private var artwork: some View {
    if let image = (state.matches(jacketID) ? state.image : nil) ?? (item.sourceType == .LOCAL ? nil : request.flatMap(loader.cachedImage)) {
      GeometryReader { proxy in
        Image(decorative: image, scale: 1).resizable().scaledToFill().frame(
          width: proxy.size.width, height: proxy.size.height
        ).clipped().accessibilityHidden(true)
      }
    } else if let emptyContent {
      emptyContent()
    } else {
      LibraryCoverPlaceholder(
        item: item, reserveTopBadge: marks.reserveTop,
        reserveBottomBadge: countOnCover != nil || isDownloaded)
    }
  }
}
private struct CoverLoadKey: Hashable {
  let identity: [UInt16]
  let request: LibraryCoverImageRequest?
  let waiting: Bool
  let missing: [UInt16]?
}

/// Resolve the two previews once, outside the three copies drawn by ComicPile.
private struct SeriesJackets: ViewModifier {
  @Environment(\.libraryCoverImageLoader) private var loader
  @Environment(\.displayScale) private var scale
  @State private var near: Preview?
  @State private var far: Preview?
  let urls: [String?]
  let size: CGSize
  let towardStart: Bool

  private struct Preview {
    let request: LibraryCoverImageRequest
    let image: CGImage
  }

  func body(content: Content) -> some View {
    let first = request(0)
    let second = request(1)
    content.comicPile(issues: [image(first, near), image(second, far)], towardStart: towardStart)
      .task(latest: first) {
        near = nil
        if let value = await preview(first), !Task.isCancelled { near = value }
      }
      .task(latest: second) {
        far = nil
        if let value = await preview(second), !Task.isCancelled { far = value }
      }
  }

  private func request(_ index: Int) -> LibraryCoverImageRequest? {
    guard size.width > 0, size.height > 0, urls.indices.contains(index), let url = urls[index]
    else { return nil }
    return LibraryCoverImageRequest(previewURL: url, drawn: size, scale: scale)
  }

  private func image(_ request: LibraryCoverImageRequest?, _ preview: Preview?) -> Image? {
    guard let request else { return nil }
    let pixels = preview?.request == request ? preview?.image : loader.cachedImage(request)
    return pixels.map { Image(decorative: $0, scale: 1) }
  }

  private func preview(_ request: LibraryCoverImageRequest?) async -> Preview? {
    guard let request, let image = try? await loader.load(request), !Task.isCancelled else { return nil }
    return Preview(request: request, image: image)
  }
}
public struct ResolvedLibraryCover: View {
  let item: ReadableItem
  let provider: LibraryCoverURLProvider
  let variant: LibraryCoverImageVariant
  let downloaded: Bool
  let read: Bool
  let fadeRead: Bool
  let showReadBadge: Bool
  let pile: Bool
  let bottomInset: CGFloat
  let empty: (() -> AnyView)?
  public init(
    item: ReadableItem, coverImageUrlProvider: @escaping LibraryCoverURLProvider,
    imageVariant: LibraryCoverImageVariant = .Grid, isDownloaded: Bool = false,
    isRead: Bool = false,
    fadeRead: Bool = false, showReadBadge: Bool = true, pile: Bool = false,
    downloadBadgeBottomInset: CGFloat = 0, emptyCoverContent: (() -> AnyView)? = nil
  ) {
    self.item = item
    provider = coverImageUrlProvider
    variant = imageVariant
    downloaded = isDownloaded
    read = isRead
    self.fadeRead = fadeRead
    self.showReadBadge = showReadBadge
    self.pile = pile
    bottomInset = downloadBadgeBottomInset
    empty = emptyCoverContent
  }
  public var body: some View {
    LibraryCover(
      item: item, coverURL: provider(item, variant), isDownloaded: downloaded, isRead: read,
      fadeRead: fadeRead,
      showReadBadge: showReadBadge, pile: pile, imageVariant: variant,
      downloadBadgeBottomInset: bottomInset, emptyCoverContent: empty)
  }
}
