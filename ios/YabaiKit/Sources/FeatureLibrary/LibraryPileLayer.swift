import CoreModel
import SwiftUI
import YabaiUI

/// Black swatches reflect silver in LoopLight. Only a missing jacket uses the generated ink.
func libraryReadingSwatches(_ item: ReadableItem, artwork: AppCoverSwatches?, loading: Bool = false) -> AppCoverSwatches {
  if let artwork { return artwork }
  if loading {
    let black = Int32(bitPattern: 0xff000000)
    return AppCoverSwatches(ambient: black, ambientSecond: black, accent: nil)
  }
  let color = libraryCoverPlaceholderSpec(item).palette.container.toArgb()
  return AppCoverSwatches(ambient: color, ambientSecond: color, accent: nil)
}

/// The layer and its transparent window share the same cover, including the menu preview.
@MainActor package struct LibraryPileArt {
  let provider: LibraryCoverURLProvider
  let visible: LibraryCoverVisibleAction
  let picture: ((ReadableItem) -> AnyView)?
  let tones: ((ReadableItem) -> LoopCoverTones)?

  package init(
    provider: @escaping LibraryCoverURLProvider = { item, _ in item.coverUrl },
    visible: @escaping LibraryCoverVisibleAction = { _, _ in },
    picture: ((ReadableItem) -> AnyView)? = nil,
    tones: ((ReadableItem) -> LoopCoverTones)? = nil
  ) {
    self.provider = provider
    self.visible = visible
    self.picture = picture
    self.tones = tones
  }

  @ViewBuilder func cover(_ item: ReadableItem) -> some View {
    if let picture {
      picture(item)
    } else {
      VisibleResolvedLibraryCover(item: item, coverImageUrlProvider: provider,
        onCoverVisible: visible, imageVariant: .GridLarge, showReadBadge: false)
    }
  }
}

@MainActor @Observable package final class LibraryPileTouch {
  var pressed = false
  var focused = false
  @ObservationIgnored var namespace: Namespace.ID?
  package init() {}
}

#if DEBUG
@MainActor final class PileBodyProbe {
  let record: (String) -> Void
  init(_ record: @escaping (String) -> Void) { self.record = record }
}

extension EnvironmentValues {
  @Entry var pileBody: PileBodyProbe? = nil
}
#endif

package struct LibraryPileLayer: View {
  let page: LibraryFoldPage
  let touch: LibraryPileTouch
  let art: LibraryPileArt
  let inPane: Bool
  let staged: Bool
  /// The selection bar needs more than one row for large text.
  let bar: CGFloat
  @Namespace private var jackets
  #if DEBUG
  @Environment(\.pileBody) private var bodyRan
  #endif

  package init(page: LibraryFoldPage, touch: LibraryPileTouch, art: LibraryPileArt, inPane: Bool = false,
               bar: CGFloat = libraryFoldBar, staged: Bool = false) {
    self.staged = staged
    self.inPane = inPane
    self.bar = bar
    self.page = page
    self.touch = touch
    self.art = art
  }

  package var body: some View {
    #if DEBUG
    let _ = bodyRan?.record("layer")
    #endif
    let metrics = page.metrics
    let items = page.books.map(\.item)
    ZStack(alignment: .top) {
      if !inPane && !staged { PileField(pile: page.pile, items: items, art: art).modifier(PileGround()) }
      ZStack(alignment: .top) {
        if !items.isEmpty {
          AppCoverPile(state: page.pile, count: items.count, coverSize: metrics.cover,
            gathered: { page.fold.pose * 2 },
            shape: { index in AppCoverShape(comic: items.indices.contains(index) && items[index].isComic) }
          ) { index in
            if items.indices.contains(index) {
              PiledBook(item: items[index], index: index, pile: page.pile, touch: touch,
                        namespace: jackets, art: art)
            }
          }
          .modifier(PilePress(touch: touch))
          .modifier(FoldedCover(fold: page.fold, metrics: metrics))
        } else if page.isLoading {
          QuietPile(cover: metrics.cover)
            .modifier(FoldedCover(fold: page.fold, metrics: metrics))
        }
        PileWordsLayer(page: page)
      }
      .modifier(PilePresence(fold: page.fold))
      .id(page.fold.reduceMotion && page.fold.isUp)
      .transition(.opacity)
      .animation(AppMotion.effects, value: page.fold.reduceMotion && page.fold.isUp)
      if !inPane {
        LinearGradient(colors: [AppBookType.coverShadow.opacity(0), AppBookType.coverShadow],
                       startPoint: .top, endPoint: .bottom)
          .frame(height: ListShade.reach + DesignTokens.Radius.radiusSheet)
          .modifier(ListShade(fold: page.fold, bar: bar))
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .allowsHitTesting(false).accessibilityHidden(true)
    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    .onAppear { touch.namespace = jackets }
  }
}

/// Beside the rail the clock keeps the page's own ground, so one ink suits all of it.
package struct PileGround: ViewModifier {
  package init() {}
  @Environment(\.loopRailVisible) private var railed
  package func body(content: Content) -> some View {
    content.clipShape(UnevenRoundedRectangle(topLeadingRadius: railed ? DesignTokens.Radius.radiusSheet : .zero))
      .ignoresSafeArea(edges: railed ? [.horizontal, .bottom] : .all)
  }
}

package struct PileField: View {
  @Environment(\.libraryCoverPalettes) private var palettes
  @Environment(\.libraryCoverGeneration) private var generation
  @Environment(\.loopColors) private var colors
  let pile: AppCoverPileState
  let items: [ReadableItem]
  let art: LibraryPileArt
  private struct Key: Hashable {
    let url: [UInt16]
    let generation: Int64
    let cache: ObjectIdentifier
  }
  @State private var resolved: [Key: LoopCoverTones] = [:]

  package init(pile: AppCoverPileState, items: [ReadableItem], art: LibraryPileArt) {
    self.pile = pile
    self.items = items
    self.art = art
  }

  package var body: some View {
    var keys: [Key] = []
    let tones = items.map { item -> LoopCoverTones in
      if let tones = art.tones { return tones(item) }
      guard !colors.highContrast else { return loopCoverTones(nil) }
      guard let url = nonblank(art.provider(item, .Grid)) ?? nonblank(art.provider(item, .GridLarge)) else {
        return loopCoverTones(libraryReadingSwatches(item, artwork: nil))
      }
      guard let palettes else { return loopCoverTones(nil) }
      let key = Key(url: textKey(url), generation: generation, cache: ObjectIdentifier(palettes))
      keys.append(key)
      return resolved[key] ?? loopCoverTones(palettes.inMemory(url))
    }
    let requests = keys
    LoopCoverField(state: pile, tones: tones.isEmpty ? [loopCoverTones(nil)] : tones)
      .task(latest: requests) {
        guard let palettes else { return }
        resolved = resolved.filter { requests.contains($0.key) }
        for key in requests where resolved[key] == nil {
          let swatches = await palettes.swatches(String(decoding: key.url, as: UTF16.self))
          guard !Task.isCancelled else { return }
          // Store slate on a miss too. A new generation gets a fresh attempt.
          resolved[key] = loopCoverTones(swatches)
        }
      }
  }
}

private struct PiledBook: View {
  @Environment(\.loopColors) private var colors
  let item: ReadableItem
  let index: Int
  let pile: AppCoverPileState
  let touch: LibraryPileTouch
  let namespace: Namespace.ID
  let art: LibraryPileArt

  var body: some View {
    let front = pile.settled == index
    art.cover(item)
      .modifier(LoopSheetSource(origin: front ? LoopSheetOrigin(namespace: namespace, key: textKey(item.id)) : nil))
      .overlay {
        if front && touch.focused {
          // AppCoverPile clips the outer half of the stroke.
          AppCoverShape(comic: item.isComic).stroke(colors.coverInk, lineWidth: 2 * LoopPileType.focusRing)
        }
      }
  }
}

private struct QuietPile: View {
  @Environment(\.loopColors) private var colors
  let cover: CGSize

  var body: some View {
    ZStack {
      ForEach([-1, 1], id: \.self) { side in
        RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover)
          .fill(colors.coverInk.opacity(0.08))
          .frame(width: cover.width * 0.8, height: cover.height * 0.8)
          .offset(x: CGFloat(side) * cover.width * 0.6)
      }
      RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover)
        .fill(colors.coverInk.opacity(0.14))
        .frame(width: cover.width, height: cover.height)
    }.frame(maxWidth: .infinity)
  }
}

private struct PilePress: ViewModifier {
  let touch: LibraryPileTouch
  func body(content: Content) -> some View {
    content.scaleEffect(touch.pressed ? AppMotion.pressedScale : 1)
      .animation(AppMotion.spatial, value: touch.pressed)
  }
}

struct PilePresence: ViewModifier {
  let fold: LibraryFoldState
  func body(content: Content) -> some View {
    content.opacity(fold.held ? 0 : 1).animation(AppMotion.effects, value: fold.held)
  }
}

private struct FoldedCover: ViewModifier {
  let fold: LibraryFoldState
  let metrics: LibraryFoldMetrics

  func body(content: Content) -> some View {
    let at = metrics.coverAt(fold.pose)
    // SwiftUI mirrors offset(x:) in right-to-left layouts.
    content.scaleEffect(CGFloat(at.scale))
      .offset(x: at.centerX - metrics.width / 2,
              y: LibraryFoldMetrics.coverTop + at.centerY - metrics.coverCenterY + fold.pulled)
  }
}

private struct ListShade: ViewModifier {
  static let reach: CGFloat = 44
  let fold: LibraryFoldState
  let bar: CGFloat
  func body(content: Content) -> some View {
    content.opacity(0.22 + 0.18 * Double(fold.pose))
      .offset(y: bar + fold.listTop - Self.reach)
  }
}
