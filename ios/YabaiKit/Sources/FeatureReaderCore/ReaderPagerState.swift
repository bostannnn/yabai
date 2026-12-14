import CoreModel
import Foundation
import Observation

/// HorizontalPager's zero-prefetch window. Position is in logical pages; translation is physical.
@MainActor @Observable public final class ReaderPagerState {
  public private(set) var pageCount: Int
  public private(set) var settledPage: Int
  public private(set) var position: Float
  public private(set) var isDragging = false
  public private(set) var isSettling = false
  public var width: Float
  public var rightToLeft: Bool
  public var userScrollEnabled = true
  public var onSettled: (Int) -> Void = { _ in }
  private var origin: Int
  private var generation = 0
  private let clock: any ReaderFrameClock
  public init(pageCount: Int, initialPage: Int = 0, width: Float = 0,
              rightToLeft: Bool = false, clock: any ReaderFrameClock) {
    self.pageCount = max(1, pageCount)
    let initial = clamped(initialPage, 0, max(0, pageCount - 1))
    settledPage = initial
    origin = initial
    position = Float(initial)
    self.width = width
    self.rightToLeft = rightToLeft
    self.clock = clock
  }
  public var currentPage: Int { clamped(Int(position.rounded()), 0, pageCount - 1) }
  public var currentPageOffsetFraction: Float { position - Float(currentPage) }
  public var visiblePages: [Int] {
    guard isDragging || isSettling else { return [settledPage] }
    let first = clamped(Int(floor(position)), 0, pageCount - 1)
    let last = clamped(Int(ceil(position)), 0, pageCount - 1)
    return first == last ? [first] : [first, last]
  }
  public func translation(for page: Int) -> Float {
    (Float(page) - position) * width * (rightToLeft ? -1 : 1)
  }
  public func syncPageCount(_ count: Int) {
    syncPageCount(count, remappingTo: currentPage)
  }
  // A new spread plan can change both the count and the meaning of every index.
  // Settle directly on its target so observers never see a temporary last page.
  package func syncPageCount(_ count: Int, remappingTo target: Int) {
    pageCount = max(1, count)
    if position > Float(pageCount - 1) || currentPage != target {
      scrollToPage(target)
    }
  }
  @discardableResult public func beginDrag() -> Bool {
    guard userScrollEnabled, width > 0 else { return false }
    generation &+= 1
    isSettling = false
    origin = currentPage
    isDragging = true
    return true
  }
  public func drag(by physicalDelta: Float) {
    guard isDragging, userScrollEnabled, width > 0 else { return }
    let logical = physicalDelta / width * (rightToLeft ? 1 : -1)
    position = clamped(position + logical, Float(max(0, origin - 1)), Float(min(pageCount - 1, origin + 1)))
  }
  public func release(velocity: Float) async throws {
    guard isDragging else { return }
    isDragging = false
    let logicalVelocity = velocity * (rightToLeft ? 1 : -1)
    let distance = position - Float(origin)
    let step = abs(logicalVelocity) > 400 ? (logicalVelocity > 0 ? 1 : -1)
      : abs(distance) > 0.5 ? (distance > 0 ? 1 : -1) : 0
    try await spring(to: clamped(origin + step, 0, pageCount - 1), stiffness: 400,
                     initialVelocity: width > 0 ? logicalVelocity / width : 0, dragOrigin: origin)
  }
  public func animateScrollToPage(_ page: Int) async throws {
    try await spring(to: clamped(page, 0, pageCount - 1), stiffness: 1500, initialVelocity: 0)
  }
  public func scrollToPage(_ page: Int) {
    generation &+= 1
    settledPage = clamped(page, 0, pageCount - 1)
    position = Float(settledPage)
    origin = settledPage
    isDragging = false
    isSettling = false
    onSettled(settledPage)
  }
  public func cancelDrag() { scrollToPage(settledPage) }
  private func spring(to target: Int, stiffness: Float, initialVelocity: Float, dragOrigin: Int? = nil) async throws {
    generation &+= 1
    let revision = generation
    isSettling = true
    isDragging = false
    let displacement = position - Float(target)
    let omega = sqrt(stiffness) // damping ratio 1: the analytic critically damped spring.
    do {
      let start = try await clock.nextFrameNanos()
      var now = start
      while revision == generation {
        try Task.checkCancellation()
        let t = Float(now - start) / 1_000_000_000
        let b = initialVelocity + omega * displacement
        let decay = exp(-omega * t)
        let x = (displacement + b * t) * decay
        let velocity = (b - omega * (displacement + b * t)) * decay
        position = clamped(Float(target) + x, Float(dragOrigin.map { max(0, $0 - 1) } ?? 0), Float(dragOrigin.map { min(pageCount - 1, $0 + 1) } ?? (pageCount - 1)))
        if abs(x) * max(width, 1) < 0.5 && abs(velocity) * max(width, 1) < 0.5 {
          scrollToPage(target)
          return
        }
        now = try await clock.nextFrameNanos()
      }
    } catch {
      if revision == generation { cancelDrag() }
      throw error
    }
  }
}
