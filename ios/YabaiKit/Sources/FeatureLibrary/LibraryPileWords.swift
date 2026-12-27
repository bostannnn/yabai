import SwiftUI
import YabaiUI

let nothingInProgress = "Nothing in progress"
let openAnything = "Open anything below to start"

struct PileWordsLayer: View {
  let page: LibraryFoldPage

  var body: some View {
    let metrics = page.metrics
    let words = page.words
    ZStack(alignment: .top) {
      if words.isEmpty {
        if page.isLoading {
          QuietWords(cover: metrics.cover)
        } else {
          VStack(spacing: .zero) {
            PileTitle(title: nothingInProgress)
            PileLine(text: openAnything, lines: 2)
          }
          .frame(height: metrics.range)
        }
      } else {
        ForEach(page.near(), id: \.self) { index in
          if words.indices.contains(index) {
            BookWords(words: words[index], metrics: metrics)
              .equatable()
              .modifier(SweptWith(pile: page.pile, index: index, travel: 130))
          }
        }
      }
    }
    .frame(maxWidth: LoopPileType.widest)
    .offset(y: metrics.cover == .zero ? libraryFoldBar : metrics.wordsTop)
    .modifier(WordsRise(fold: page.fold))
  }
}

private struct WordsRise: ViewModifier {
  let fold: LibraryFoldState
  func body(content: Content) -> some View {
    content.opacity(Double(1 - pileRamp(fold.pose, 0.03, 0.34)))
      .offset(y: fold.pulled - (fold.reduceMotion ? 0 : fold.scrolled * 0.42))
  }
}

struct SweptWith: ViewModifier {
  let pile: AppCoverPileState
  let index: Int
  let travel: CGFloat
  func body(content: Content) -> some View {
    let distance = pile.distance(index)
    content.offset(x: CGFloat(distance) * travel)
      .opacity(Double(1 - pileRamp(abs(distance), 0.08, 0.55)))
  }
}

struct BookWords: View, Equatable {
  let words: LibraryPileWords
  let metrics: LibraryFoldMetrics

  var body: some View {
    VStack(spacing: .zero) {
      // The stacked header reserves a byline and three facts. Reuse an empty row for the title.
      PileTitle(title: words.title, compact: metrics.compactWords,
                spareLine: metrics.stacked && (words.line == nil || words.facts.count < 3))
        .overlay(alignment: .topTrailing) { PileMore(line: metrics.titleLine) }
      if !metrics.compactWords, let line = words.line { PileLine(text: line, lines: 1) }
      PileProgress(words: words)
        .frame(maxWidth: min(max(0, metrics.width - wordsInset * 2),
                             factsWidth * min(1.3, metrics.titleLine / 31)))
        .frame(height: LoopPileType.lineHeight)
        .padding(.top, AppLayout.controlInset)
      PileFacts(facts: words.facts, stacked: metrics.stacked)
        .padding(.top, LoopPileType.gap)
    }
    .fixedSize(horizontal: false, vertical: true)
  }
}

private struct PileMore: View {
  @Environment(\.loopColors) private var colors
  let line: CGFloat
  var body: some View {
    AppIcon(.MoreHoriz, size: AppLayout.fieldIcon)
      .foregroundStyle(colors.coverSecondInk)
      .frame(height: line).padding(.trailing, wordsInset)
  }
}

private struct PileTitle: View {
  @Environment(\.loopColors) private var colors
  @Environment(\.dynamicTypeSize) private var type
  #if DEBUG
  @Environment(\.pileBody) private var bodyRan
  #endif
  let title: String
  var compact = false
  var spareLine = false

  var body: some View {
    #if DEBUG
    let _ = bodyRan?.record(title)
    #endif
    TitleFit {
      Text(verbatim: title).loopText(LoopPileType.title)
        .lineLimit(1).minimumScaleFactor(LoopPileType.least.size / LoopPileType.title.size)
      Text(verbatim: title).loopText(LoopPileType.least)
        .lineLimit(compact ? 1 : (type.isAccessibilitySize && spareLine ? 3 : 2))
        .minimumScaleFactor(type.isAccessibilitySize ? LoopPileType.least.size / LoopPileType.title.size : 1)
    }
    .clipShape(BesideCut()).multilineTextAlignment(.center)
    .foregroundStyle(colors.coverInk)
    .padding(.horizontal, AppLayout.iconTouchSize)
  }
}

/// Hides the candidate that lies aside. A tail reaches below its tight line, so nothing is cut above and below.
private struct BesideCut: Shape {
  func path(in rect: CGRect) -> Path { Path(rect.insetBy(dx: 0, dy: -rect.height)) }
}

/// Ask the 20-point fallback for its unwrapped width. Only if that cannot fit
/// do we give it two lines. Keep measuring candidates outside the clipped frame.
private struct TitleFit: Layout {
  private func single(_ width: CGFloat?, _ views: Subviews) -> Bool {
    guard let width, let least = views.last else { return true }
    return least.sizeThatFits(.unspecified).width <= width
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let view = single(proposal.width, subviews) ? subviews.first : subviews.last
    let size = view?.sizeThatFits(.init(width: proposal.width, height: nil)) ?? .zero
    return CGSize(width: proposal.width ?? size.width, height: size.height)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    let one = single(bounds.width, subviews)
    for (index, child) in subviews.enumerated() {
      let x = (index == 0) == one ? bounds.midX : bounds.maxX + bounds.width
      child.place(at: CGPoint(x: x, y: bounds.minY), anchor: .top,
                  proposal: .init(width: bounds.width, height: nil))
    }
  }
}

private struct PileLine: View {
  @Environment(\.loopColors) private var colors
  let text: String
  let lines: Int

  var body: some View {
    Text(verbatim: text).loopText(LoopPileType.line).lineLimit(lines)
      .multilineTextAlignment(.center).foregroundStyle(colors.coverSecondInk)
      .padding(.horizontal, wordsInset).padding(.top, LoopPileType.lineGap)
  }
}

extension LibraryPileWords {
  func progressParts(width: CGFloat) -> [Float] {
    guard let series, series.read.indices.contains(series.index) else { return [share] }
    guard width >= CGFloat(series.count) * 7 else { return [series.overallShare(current: share)] }
    var parts = series.read
    parts[series.index] = share
    return parts
  }
}

struct PileProgress: View {
  @Environment(\.loopColors) private var colors
  @Environment(\.layoutDirection) private var direction
  let words: LibraryPileWords

  var body: some View {
    let ink = colors.coverInk
    let rtl = direction == .rightToLeft
    Canvas { context, size in
      let parts = words.progressParts(width: size.width)
      let gap = AppLayout.tinyGap
      let part = (size.width + gap) / CGFloat(max(1, parts.count)) - gap
      guard part > 0 else { return }
      for (index, read) in parts.enumerated() {
        let start = CGFloat(index) * (part + gap)
        func path(_ width: CGFloat) -> Path {
          let rect = CGRect(x: rtl ? size.width - start - width : start, y: 0,
                            width: width, height: size.height)
          return Path(roundedRect: rect, cornerRadius: size.height / 2)
        }
        context.fill(path(part), with: .color(ink.opacity(0.24)))
        let share = read
        if share > 0 { context.fill(path(part * CGFloat(share)), with: .color(ink)) }
      }
    }
  }
}

private struct PileFacts: View {
  @Environment(\.loopColors) private var colors
  let facts: [String]
  let stacked: Bool

  var body: some View {
    Group {
      if stacked || facts.count == 1 {
        VStack(spacing: .zero) { labels }
      } else {
        SpacedFacts { labels }
      }
    }
    .foregroundStyle(colors.coverInk).monospacedDigit()
    .padding(.horizontal, wordsInset)
  }

  @ViewBuilder private var labels: some View {
    ForEach(Array(facts.enumerated()), id: \.offset) { index, text in
      Text(verbatim: text)
        .loopText(index == 0 && facts.count > 1
          ? LoopPileType.fact.adjusted(weight: AppWeight.heavy) : LoopPileType.fact)
        .lineLimit(1).minimumScaleFactor(0.8)
    }
  }
}

/// Match the progress line, growing to the intrinsic width of longer facts.
private struct SpacedFacts: Layout {
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
    let ideal = sizes.reduce(CGFloat.zero) { $0 + $1.width } + CGFloat(max(0, sizes.count - 1)) * LoopPileType.gap
    return CGSize(width: min(proposal.width ?? .infinity, max(factsWidth, ideal)),
                  height: sizes.map(\.height).max() ?? 0)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    let widths = subviews.map { $0.sizeThatFits(.unspecified).width }
    let total = widths.reduce(0, +)
    let spaces = CGFloat(max(1, widths.count - 1))
    let gap = max(LoopPileType.gap, (bounds.width - total) / spaces)
    let scale = min(1, max(0, bounds.width - gap * spaces) / max(1, total))
    var x = bounds.minX
    for (view, width) in zip(subviews, widths) {
      view.place(at: CGPoint(x: x, y: bounds.minY), proposal: .init(width: width * scale, height: nil))
      x += width * scale + gap
    }
  }
}

private struct QuietWords: View {
  @Environment(\.loopColors) private var colors
  let cover: CGSize

  var body: some View {
    VStack(spacing: AppLayout.headingGap) {
      Capsule().frame(width: cover.width, height: AppLayout.settingsIcon)
      Capsule().frame(width: cover.width * 0.8, height: AppLayout.sheetLabelTop)
      Capsule().frame(width: factsWidth, height: LoopPileType.lineHeight)
    }.foregroundStyle(colors.coverInk.opacity(0.14))
  }
}
