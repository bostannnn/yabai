import CoreModel
import SwiftUI
import YabaiUI

/// Test hooks for the mounted pass and its static text.
@MainActor protocol LibraryTimelineObserver: AnyObject, Sendable {
  func timelineChanged(_ running: Bool)
  func stripBodyEvaluated()
}

extension LibraryTimelineObserver {
  func stripBodyEvaluated() {}
}

extension EnvironmentValues {
  @Entry package var libraryMarqueesEnabled = true
  @Entry var libraryTimelineObserver: (any LibraryTimelineObserver)? = nil
  @Entry package var libraryFrontScreen: ObjectIdentifier? = nil
}

struct LibraryCardMarqueeState: Equatable {
  static let delay: TimeInterval = 1.2
  private static let speed: CGFloat = 30
  let distance: CGFloat
  var duration: TimeInterval { distance / Self.speed }

  init(title: String, textWidth: CGFloat, availableWidth: CGFloat) {
    distance = title.utf16.count >= 32 && availableWidth > 0 && textWidth > availableWidth
      ? textWidth + availableWidth / 3 : 0
  }

  func offset(elapsed: TimeInterval) -> CGFloat {
    let travel = max(0, elapsed - Self.delay) * Self.speed
    return elapsed >= Self.delay + duration ? 0 : -travel
  }
}

/// One entry per mounted title. Hidden cards keep their measurement, never a running clock.
@MainActor final class LibraryTitleWidthCache {
  struct Key: Hashable {
    let title: [UInt16]
    let style: AppTextStyle
    let width: CGFloat
  }
  private var last: (Key, CGFloat)?

  func width(for key: Key, measure: () -> CGFloat) -> CGFloat {
    if let last, last.0 == key { return last.1 }
    let width = measure()
    last = (key, width)
    return width
  }
}

private struct LibraryCardTitle: View {
  let title: String
  let style: AppTextStyle
  @Environment(\.scenePhase) private var phase
  @Environment(\.libraryMarqueesEnabled) private var enabled
  @State private var visible = false
  @State private var cache = LibraryTitleWidthCache()

  var body: some View {
    GeometryReader { geometry in
      let width = geometry.size.width
      if enabled && visible && phase == .active && width > 0 {
        let key = LibraryTitleWidthCache.Key(title: textKey(title), style: style, width: width)
        let measured = cache.width(for: key) {
          appMeasuredTextLines(title, style: style, width: .greatestFiniteMagnitude, wrap: false)
            .first?.width ?? 0
        }
        let pass = LibraryCardMarqueeState(title: title, textWidth: measured, availableWidth: width)
        if pass.distance > 0 {
          LibraryTitlePass(title: title, gap: width / 3, pass: pass).id(key)
        } else {
          resting
        }
      } else {
        resting
      }
    }
    .onGeometryChange(for: Bool.self) { proxy in
      // A horizontal shelf can remain mounted outside the vertical library viewport.
      var area = CGRect(origin: .zero, size: proxy.size)
      if let strip = proxy.bounds(of: .scrollView(axis: .horizontal)) { area = area.intersection(strip) }
      if let page = proxy.bounds(of: .scrollView(axis: .vertical)) { area = area.intersection(page) }
      return !area.isEmpty
    } action: { visible = $0 }
    .font(style.font)
  }

  private var resting: some View {
    Text(title).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct LibraryTitlePass: View {
  let title: String
  let gap: CGFloat
  let pass: LibraryCardMarqueeState
  @Environment(\.libraryTimelineObserver) private var observer
  @State private var moving = false
  @State private var settled = false

  var body: some View {
    ZStack(alignment: .topLeading) {
      if settled {
        Text(title).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
      } else {
        LibraryTitleStrip(title: title, gap: gap)
          .drawingGroup()
          .offset(x: moving ? -pass.distance : 0)
      }
    }.task {
      moving = false
      settled = false
      do {
        try await Task.sleep(for: .seconds(LibraryCardMarqueeState.delay))
        try Task.checkCancellation()
        withAnimation(.linear(duration: pass.duration)) { moving = true }
        observer?.timelineChanged(true)
        defer { observer?.timelineChanged(false) }
        try await Task.sleep(for: .seconds(pass.duration))
        try Task.checkCancellation()
        settled = true
      } catch { return }
    }
  }
}

private struct LibraryTitleStrip: View {
  let title: String
  let gap: CGFloat
  @Environment(\.libraryTimelineObserver) private var observer

  var body: some View {
    let _ = observer?.stripBodyEvaluated()
    HStack(spacing: gap) {
      Text(title).fixedSize()
      Text(title).fixedSize()
    }.fixedSize()
  }
}

extension LibraryCoverSize {
  func byline(for item: ReadableItem, title: String) -> String? {
    item.gridByline(variant: libraryGridCoverImageVariant(gridCellSizeDp: cellSizeDp), title: title)
  }
}

func coverStateDescription(outOfReach: Bool, front: ReadableItem?) -> String? {
  let reach = outOfReach ? "Not on this device" : nil
  guard let front else { return reach }
  let title = itemSeriesBrowsePrimaryText(item: front)
  let issue = title.range(of: " - ", options: .literal).map { String(title[..<$0.lowerBound]) } ?? title
  return [reach, "next: " + issue].compactMap { $0 }.joined(separator: ", ")
}

private struct StackVisibility: Hashable {
  let stack: LibrarySeriesStack
  let variant: LibraryCoverImageVariant
  let generation: Int64
}

/// The first resolved issue may inherit the root image. Later issues need a fresh painter.
@MainActor final class LibraryJacketIdentity {
  private var root: [UInt16]?
  private var first: [UInt16]?

  func of(rootID: String, frontID: String?) -> String {
    let key = textKey(rootID)
    if root != key { root = key; first = nil }
    guard let frontID else { return rootID }
    let id = textKey(frontID)
    if first == nil { first = id }
    return first == id ? rootID : frontID
  }
}

public struct LibraryCoverActionCard: View {
  @Environment(\.libraryOnlineCoverSources) private var online
  @State private var jacket = LibraryJacketIdentity()
  @Environment(\.libraryCoverGeneration) private var generation
  let stack: LibrarySeriesStack?
  let pileToStart: Bool
  let onCoverVisible: LibraryCoverVisibleAction
  let countOnCover: String?
  let spokenProgress: String?
  @Environment(\.loopColors) private var colors
  @Environment(\.appTheme) private var theme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  let item: ReadableItem
  let title: String
  let provider: LibraryCoverURLProvider
  let variant: LibraryCoverImageVariant
  let downloaded: Bool
  let read: Bool
  let outOfReach: Bool
  let fadeRead: Bool
  let showReadBadge: Bool
  let showTitle: Bool
  let supporting: String?
  let trailing: String?
  let trailingLines: Int
  let reserveTrailing: Bool
  let gridSize: LibraryCoverSize?
  let pile: Bool
  let progress: Float?
  let rating: LibraryRatingBadgeState?
  let selection: Bool?
  let action: () -> Void
  let menu: [AppContextAction]
  let reserveAction: Bool
  public init(
    item: ReadableItem, title: String, coverImageUrlProvider: @escaping LibraryCoverURLProvider,
    imageVariant: LibraryCoverImageVariant = .Grid, isDownloaded: Bool = false,
    isRead: Bool = false,
    fadeRead: Bool = false, outOfReach: Bool = false, showReadBadge: Bool = true, showTitle: Bool = true,
    supportingText: String? = nil, trailingText: String? = nil, trailingLines: Int = 1, reserveTrailingLine: Bool = false,
    gridSize: LibraryCoverSize? = nil, coverPile: Bool = false,
    stack: LibrarySeriesStack? = nil, pileToStart: Bool = false,
    onCoverVisible: @escaping LibraryCoverVisibleAction = { _, _ in },
    countOnCover: String? = nil, spokenProgress: String? = nil, progress: Float? = nil, rating: LibraryRatingBadgeState? = nil,
    selection: Bool? = nil, reserveAction: Bool = false,
    contextActions: [AppContextAction] = [], onClick: @escaping () -> Void
  ) {
    self.item = item
    self.title = title
    provider = coverImageUrlProvider
    variant = imageVariant
    downloaded = isDownloaded
    read = isRead
    self.outOfReach = outOfReach
    self.fadeRead = fadeRead
    self.showReadBadge = showReadBadge
    self.showTitle = showTitle
    supporting = supportingText
    trailing = trailingText
    self.trailingLines = trailingLines
    reserveTrailing = reserveTrailingLine
    self.gridSize = gridSize
    pile = coverPile
    self.stack = stack
    self.pileToStart = pileToStart
    self.onCoverVisible = onCoverVisible
    self.countOnCover = countOnCover
    self.spokenProgress = spokenProgress
    self.progress = progress
    self.rating = rating
    self.selection = selection
    action = onClick
    menu = contextActions
    self.reserveAction = reserveAction
  }
  var reachabilityOpacity: Double { outOfReach ? 0.6 : 1 }

  var spokenDetails: String {
    [supporting, trailing, read ? "Read" : nil, downloaded ? "Downloaded" : nil,
     coverStateDescription(outOfReach: outOfReach, front: stack?.front), spokenProgress,
     rating?.contentDescription, selection == false ? "Not selected" : nil]
      .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
  }

  private var titleStyle: AppTextStyle {
    if let gridSize {
      return gridSize == .Large || gridSize == .Huge ? LoopReadingLayout.largerGridTitle : LoopReadingLayout.gridTitle
    }
    if reserveTrailing { return LoopReadingLayout.gridTitle }
    return DesignTokens.Typography.labelMedium
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: LibraryCardLayout.metadataGap) {
      AppCoverButton(title, feedback: .jacket, action: action) {
        cover.aspectRatio(CGFloat(LibraryCoverAspectRatio), contentMode: .fit)
          .opacity(reachabilityOpacity)
          .animation(reduceMotion ? nil : AppMotion.effects, value: outOfReach)
          .modifier(GridJacketOrigin(id: reserveAction ? item.id : nil))
          .animation(reduceMotion ? nil : AppMotion.spatial, value: selection)

      }
      if gridSize != nil, showTitle || progress != nil {
        // Keep the jacket free of chrome and all grid titles on the same baseline.
        AppProgressBar(fraction: Double(progress ?? 0), height: LoopReadingLayout.gridTrackHeight, isReadingProgress: true)
          .opacity(progress == nil ? 0 : 1)
          .accessibilityHidden(true)
      }
      if showTitle {
        AppCoverButton(title, action: action) {
          let style = AppBookType.title(title, style: titleStyle)
          Group {
            if gridSize == nil && typeSize <= .large && !reduceMotion && title.utf16.count >= 32 {
              LibraryCardTitle(title: title, style: style)
                .frame(height: style.lineHeight).clipped()
            } else {
              // Two lines of room at every cover size, so the counts of a row stand at one height.
              Text(title).appTextStyle(style)
                .multilineTextAlignment(.leading)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)
                .appTextRoom(style, lines: gridSize == nil || typeSize.isAccessibilitySize ? nil : 2)
                .appDynamicType()
            }
          }.foregroundStyle(selection == true ? colors.action : theme.colors[.onSurface].color)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      if let gridSize, typeSize <= .large, gridSize == .Large || gridSize == .Huge {
        HStack(alignment: .firstTextBaseline, spacing: AppLayout.smallGap) {
          if let supporting {
            Text(supporting).loopText(LoopReadingLayout.gridByline).lineLimit(1)
          }
          Spacer(minLength: .zero)
          if let trailing {
            Text(trailing).loopText(LoopReadingLayout.bookProgress).monospacedDigit()
              .lineLimit(1).layoutPriority(1)
          }
        }
        .foregroundStyle(theme.colors[.onSurfaceVariant].color)
        .frame(minHeight: LoopReadingLayout.gridByline.lineHeight)
      } else {
        stackedMetadata
      }
    }
    // Cover and title share the same tap handler. Keep a single focus target even in cover-only mode.
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(title)
    .accessibilityValue(spokenDetails)
    .accessibilityAddTraits(selection == true ? [.isButton, .isSelected] : .isButton)
    .accessibilityAction { action() }
    .appContextMenu(menu)
  }

  // Hide only the percentage that duplicates Small’s progress track.
  // VoiceOver still gets the full value, including any page or issue count.
  var showsTrailingLabel: Bool {
    guard gridSize != .Tiny else { return false }
    if gridSize == .Small {
      guard let trailing else { return false }
      return progress == nil || !trailing.hasSuffix("%") || item.issueCount != nil
    }
    return trailing != nil || reserveTrailing && showTitle
  }

  @ViewBuilder private var stackedMetadata: some View {
    if let supporting {
      Text(supporting).appTextStyle(gridSize != nil ? LoopReadingLayout.shelfByline : DesignTokens.Typography.bodySmall)
        .multilineTextAlignment(.leading)
        .appDynamicType().foregroundStyle(theme.colors[.onSurfaceVariant].color)
        .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
    }
    if showsTrailingLabel {
      Text(trailing ?? "\u{00a0}")
        .appTextStyle(reserveTrailing ? LoopReadingLayout.bookProgress : DesignTokens.Typography.labelSmall)
        .appDynamicType().monospacedDigit().foregroundStyle(theme.colors[.onSurfaceVariant].color)
        .lineLimit(typeSize.isAccessibilitySize ? 2 : trailingLines)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityHidden(trailing == nil)
    }
  }

  @ViewBuilder private var cover: some View {
    let front = stack.flatMap { nonblank(provider($0.front, variant)) }
    let previews = stack?.behind.prefix(2) ?? []
    let face = LibraryCover(
      item: item, coverURL: front ?? provider(item, variant), isDownloaded: downloaded, isRead: read,
      fadeRead: fadeRead,
      showReadBadge: showReadBadge, pile: pile, imageVariant: variant,
      progress: gridSize != nil ? nil : progress,
      rating: rating, selection: selection, countOnCover: countOnCover, pileToStart: pileToStart,
      behindURLs: previews.map { nonblank(provider($0, .ShelfPreview)) },
      waitingForFront: stack != nil && front == nil,
      jacketID: item.isComicSeries ? jacket.of(rootID: item.id, frontID: stack?.front.id) : nil)
    if item.isComicSeries {
      face.task(latest: stack.map { StackVisibility(stack: $0, variant: variant, generation: generation) }) {
        guard let stack else { return }
        onCoverVisible(stack.front, variant)
        for issue in previews { onCoverVisible(issue, .ShelfPreview) }
      }
      .onLatest(of: online) { previous, current in
        guard let stack else { return }
        @MainActor func retry(_ issue: ReadableItem, _ size: LibraryCoverImageVariant) {
          guard current.contains(issue.sourceType), !previous.contains(issue.sourceType),
                nonblank(provider(issue, size)) == nil else { return }
          onCoverVisible(issue, size)
        }
        retry(stack.front, variant)
        for issue in previews { retry(issue, .ShelfPreview) }
      }
    } else if (item.issueCount ?? 0) > 1 && !item.isComicSeries {
      face.librarySeriesStack()
    } else { face }
  }
}
private enum LibraryCardLayout {
  static let metadataGap = AppLayout.countGap
  static let selectedRing: CGFloat = 3
}
