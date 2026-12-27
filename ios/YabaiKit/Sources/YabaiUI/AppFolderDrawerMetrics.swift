import Foundation

/// All distances use the same units. The first four edges grow the stack, then each
/// new edge displaces the oldest one. The last folder carries the stack off screen.
public nonisolated struct AppFolderDrawerMetrics: Sendable, Equatable {
    public static let edges = 4
    public static let hidden: CGFloat = 4.6
    public let pitch, edge: CGFloat

    public init(pitch: CGFloat, edge: CGFloat) {
        self.pitch = pitch
        self.edge = edge
    }

    public func reached(scrolled: CGFloat, count: Int) -> CGFloat {
        guard scrolled > 0, count > 0, pitch > edge else { return 0 }
        let growing = pitch - edge
        let whole = scrolled / growing
        let limit = CGFloat(Self.edges)
        return min(CGFloat(count - 1), whole <= limit ? whole : limit + (scrolled - growing * limit) / pitch)
    }

    public func top(index: Int, scrolled: CGFloat, count: Int) -> CGFloat {
        let front = reached(scrolled: scrolled, count: count)
        guard CGFloat(index) < front else { return CGFloat(index) * pitch - scrolled }
        let leaving = front >= CGFloat(count - 1) ? max(0, scrolled - scrolledTo(index: count - 1)) : 0
        return edge * (CGFloat(index) - max(0, front - CGFloat(Self.edges))) - leaving
    }

    public func depth(index: Int, scrolled: CGFloat, count: Int) -> CGFloat {
        max(0, reached(scrolled: scrolled, count: count) - CGFloat(index))
    }

    public func scrolledTo(index: Int) -> CGFloat {
        CGFloat(index) * pitch - edge * CGFloat(min(index, Self.edges))
    }

    public static func scale(depth: CGFloat) -> CGFloat { 1 - 0.034 * min(depth, CGFloat(edges + 1)) }
    public static func dim(depth: CGFloat) -> CGFloat { min(0.62, max(0, 0.2 * depth)) }

    public func range(scrolled: CGFloat, viewport: CGFloat, count: Int, height: CGFloat) -> Range<Int> {
        guard count > 0, pitch > 0, viewport > 0, scrolled + viewport > 0,
              scrolled < CGFloat(count - 1) * pitch + height else { return 0..<0 }
        let first = Int(max(0, ceil(reached(scrolled: scrolled, count: count) - Self.hidden)))
        let end = Int(min(CGFloat(count), ceil((scrolled + viewport) / pitch) + 2))
        return first..<max(first, end)
    }
}
