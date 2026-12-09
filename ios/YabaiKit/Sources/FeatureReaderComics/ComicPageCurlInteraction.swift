import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

@MainActor public final class ComicPageCurlInteraction: PageCurlDrag, Hashable {
  public let turn: PageCurlTurn
  public let targetSpreadIndex: Int
  public let grab: ReaderOffset
  public let frames: PageCurlFrames
  public nonisolated static func == (a: ComicPageCurlInteraction, b: ComicPageCurlInteraction)
    -> Bool
  {
    a.turn == b.turn && a.targetSpreadIndex == b.targetSpreadIndex && a.grab == b.grab
      && a.frames == b.frames
  }
  public nonisolated func hash(into hasher: inout Hasher) {
    hasher.combine(turn)
    hasher.combine(targetSpreadIndex)
    hasher.combine(grab)
    hasher.combine(frames)
  }
  public init(
    turn: PageCurlTurn, targetSpreadIndex: Int, grab: ReaderOffset, frames: PageCurlFrames
  ) {
    self.turn = turn
    self.targetSpreadIndex = targetSpreadIndex
    self.grab = grab
    self.frames = frames
  }
}
@MainActor public func buildComicPageCurlInteraction(
  turn: PageCurlTurn, targetSpreadIndex: Int, grab: ReaderOffset, currentPage: CGImage,
  adjacentPage: CGImage
) -> ComicPageCurlInteraction {
  .init(
    turn: turn, targetSpreadIndex: targetSpreadIndex, grab: grab,
    frames: pageCurlFrames(turn: turn, currentPage: currentPage, adjacentPage: adjacentPage))
}
