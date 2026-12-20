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
    downloadBadgeBottomInset: CGFloat = 0, emptyCoverContent: (() -> AnyView)? = nil
  ) {
    self.item = item
    url = coverURL
    self.isDownloaded = isDownloaded
    self.isRead = isRead
    self.fadeRead = fadeRead
    self.showReadBadge = showReadBadge
    self.pile = pile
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
      let printed = asPrinted && request != nil ? state.aspect : nil
      let size =
        printed.map { ratio in
          CGSize(
            width: min(available.width, available.height * CGFloat(ratio)),
            height: min(available.height, available.width / CGFloat(ratio)))
        } ?? available
      Group {
        if piled { face.comicPile() } else { face }
      }.frame(width: size.width, height: size.height)
        .frame(
          width: proxy.size.width - (piled ? AppCoverShape.pileDepth : 0), height: available.height,
          alignment: .bottom)
    }.task(id: CoverLoadKey(identity: textKey(item.id), request: request)) {
      try? await state.load(identity: item.id, request: request, loader: loader)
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
      selection: selection, issueCount: pile ? item.issueCount : nil)
  }
  @ViewBuilder private var artwork: some View {
    if let image = state.image ?? (item.sourceType == .LOCAL ? nil : request.flatMap(loader.cachedImage)) {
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
        reserveBottomBadge: false)
    }
  }
}
private struct CoverLoadKey: Hashable {
  let identity: [UInt16]
  let request: LibraryCoverImageRequest?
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
