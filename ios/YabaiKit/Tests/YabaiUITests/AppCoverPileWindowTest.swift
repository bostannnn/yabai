#if os(macOS)
import AppKit
import SwiftUI
import Synchronization
import Testing
@testable import YabaiUI

private final class PileProbe: Sendable {
    let bodies = Mutex(0)
    let placements = Mutex(0)
}

private struct CountPlacement: Layout {
    let probe: PileProbe

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        probe.placements.withLock { $0 += 1 }
        for child in subviews { child.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size)) }
    }
}

private struct CountedCover: View {
    let probe: PileProbe
    var body: some View {
        probe.bodies.withLock { $0 += 1 }
        return CountPlacement(probe: probe) { Color.orange }
    }
}

@Observable @MainActor private final class Fold {
    var progress: Float = 0
}

@MainActor struct AppCoverPileWindowTest {
    @Test func aSwipeTurnsThePileWithoutLayingItOutAgain() throws {
        let clock = ManualPileClock()
        let pile = AppCoverPileState(count: 8, clock: clock)
        let probe = PileProbe()
        let fold = Fold()
        let view = AppCoverPile(state: pile, count: 8, coverSize: CGSize(width: 128, height: 192),
                                gathered: { fold.progress }) { _ in CountedCover(probe: probe) }
            .environment(\._accessibilityReduceMotion, false)
            .frame(width: 393, height: 360)
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(x: 0, y: 0, width: 393, height: 360)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        window.orderFront(nil)
        defer { window.orderOut(nil); window.contentView = nil }
        func frame() {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02))
            host.layoutSubtreeIfNeeded()
            host.displayIfNeeded()
        }
        func picture() throws -> Data {
            let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            return Data(bytes: try #require(bitmap.bitmapData), count: bitmap.bytesPerRow * bitmap.pixelsHigh)
        }
        frame()
        let rest = try picture()
        let bodies = probe.bodies.withLock { $0 }
        let placements = probe.placements.withLock { $0 }
        #expect(bodies >= 7 && placements >= 7)
        pile.take()
        for step in 1...10 {
            pile.pull(Float(step) * 0.042)
            frame()
        }
        #expect(pile.position > 0.39 && pile.front == 0)
        let dragged = try picture()
        #expect(rest != dragged)
        pile.letGo(speed: 0, landing: .init(flick: 2, gentle: 5))
        for step in 1...12 {
            clock.frame?(Double(step) / 60)
            frame()
        }
        let returning = try picture()
        #expect(returning != dragged)
        clock.frame?(2)
        frame()
        #expect(pile.position == 0 && !pile.isMoving)
        for step in 1...10 {
            fold.progress = Float(step) / 10
            frame()
        }
        let folded = try picture()
        #expect(folded != rest)
        #expect(probe.bodies.withLock { $0 } == bodies)
        #expect(probe.placements.withLock { $0 } == placements)
    }
}
#endif
