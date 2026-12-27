import SwiftUI
import YabaiUI

/// The only Dynamic Type input for the header. Android's largest scale is 2.
@propertyWrapper public struct LibraryFoldFontScale: DynamicProperty {
  @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
  public init() {}
  public var wrappedValue: Float { Float(min(unit, 2)) }
}

public enum LibraryFoldContent: String, Sendable { case books = "Books", line = "Line" }

public let libraryFoldBar: CGFloat = 59
let libraryFoldCoverRatio: CGFloat = 1.5
let smallCover = CGSize(width: 34, height: 51)
let foldBackRoom: CGFloat = 52
let smallCoverStart: CGFloat = 20
let wideWindow: CGFloat = 600
let wordsInset: CGFloat = 24
let factsWidth: CGFloat = 250
let largeFoldText: Float = 1.3
private let titleLineHeight: CGFloat = 31
private let lineHeight: CGFloat = 54

public struct LibraryFoldedCover: Hashable, Sendable {
  public let centerX, centerY: CGFloat
  public let scale: Float
}

/// Heights start at the foot of the status bar.
public struct LibraryFoldMetrics: Hashable, Sendable {
  public static let coverTop: CGFloat = 65
  static let wordsGap: CGFloat = 15
  public let width, height: CGFloat
  public let cover: CGSize
  public let stacked, startsUp: Bool
  public let titleLine: CGFloat
  public var leadingRoom: CGFloat = 0
  public var compactWords = false

  public var range: CGFloat { height - libraryFoldBar }
  public var coverCenterY: CGFloat { Self.coverTop + cover.height / 2 }
  public var wordsTop: CGFloat {
    let words = lineHeight * (titleLine / titleLineHeight)
    return cover == .zero
      ? libraryFoldBar + (range - words) / 2
      : Self.coverTop + cover.height + Self.wordsGap
  }

  public func coverAt(_ progress: Float) -> LibraryFoldedCover {
    let rise = CGFloat(pileRamp(progress, 0.1, 1))
    let size = cover.width + (smallCover.width - cover.width) * CGFloat(pileRamp(progress, 0, 1))
    let tall = size * (cover.height / cover.width)
    let left = (width - cover.width) / 2
    return LibraryFoldedCover(
      centerX: left + (smallCoverStart + leadingRoom - left) * rise + size / 2,
      centerY: Self.coverTop + (2 - Self.coverTop) * rise + tall / 2,
      scale: Float(size / cover.width))
  }

  public func booksAside(aside: CGFloat, down: CGFloat) -> Int? {
    guard down >= Self.coverTop else { return nil }
    let away = abs(aside) / cover.width
    if down > Self.coverTop + cover.height || away <= 0.5 { return 0 }
    let direction = aside < 0 ? -1 : 1
    if away <= 1 { return direction }
    return away <= 1.16 ? direction * 2 : nil
  }
}

/// Only the window height and the header's limits include the status bar.
public func libraryFoldMetrics(
  width: CGFloat, height: CGFloat, statusBar: CGFloat, fontScale: Float,
  content: LibraryFoldContent = .books
) -> LibraryFoldMetrics {
  let startsUp = libraryStartsUp(height: height)
  let largeText = fontScale >= largeFoldText
  let stacked = fontScale >= 1.6 || Float(factsWidth) * fontScale > Float(width - wordsInset * 2)
  let text = CGFloat(max(1, fontScale))
  let titleLine = titleLineHeight * text
  if content == .line {
    return LibraryFoldMetrics(
      width: width, height: 139 + lineHeight * text, cover: .zero, stacked: stacked,
      startsUp: startsUp, titleLine: titleLine)
  }
  func wordsHeight(stacked: Bool, compact: Bool) -> CGFloat {
    let titles: CGFloat = largeText && !compact ? 1.5 : 1
    let facts: CGFloat = stacked ? 3 : 1
    let lines = titleLineHeight * titles + (compact ? 0 : 20) + 17 * facts
    return LibraryFoldMetrics.wordsGap + lines * text + (compact ? 32 : 45)
  }
  let available = height - statusBar - LibraryFoldMetrics.coverTop
  let compact = available < 96 + wordsHeight(stacked: stacked, compact: false)
  let stackFacts = compact ? Float(factsWidth) * fontScale > Float(min(width - wordsInset * 2, 560)) : stacked
  let words = wordsHeight(stacked: stackFacts, compact: compact)
  let share = height * (largeText ? 0.68 : 0.57)
  let most = min(max(share, 420), largeText ? 640 : 540)
  let room = min(most, height - 40) - statusBar - LibraryFoldMetrics.coverTop - words
  let widest = width >= wideWindow ? 200 : min(width * 0.4103, 180)
  let minimum = max(smallCover.height, min(96, available - words))
  let coverHeight = max(minimum, min(room, widest * libraryFoldCoverRatio))
  let cover = CGSize(width: coverHeight / libraryFoldCoverRatio, height: coverHeight)
  return LibraryFoldMetrics(
    width: width, height: LibraryFoldMetrics.coverTop + coverHeight + words, cover: cover,
    stacked: stackFacts, startsUp: startsUp, titleLine: titleLine, compactWords: compact)
}

public func libraryListSlidesUp(size: CGSize, fontScale: Float) -> Bool {
  libraryStartsUp(height: size.height)
    || LoopReadingLayout.paneWidth(size, largeType: fontScale >= largeFoldText) == nil
}

public func libraryStartsUp(height: CGFloat) -> Bool { height < 480 }

func libraryFoldGoal(
  scrolled: CGFloat, range: CGFloat, velocity: CGFloat, flick: CGFloat = 120
) -> CGFloat {
  if velocity > flick { return range }
  if velocity < -flick { return 0 }
  return scrolled > range * 0.42 ? range : 0
}

func libraryFoldEndsBetween(scrolled: CGFloat, target: CGFloat, range: CGFloat) -> Bool {
  scrolled > 0 && scrolled < range && target > 0 && target < range
}
