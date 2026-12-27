import SwiftUI
import Testing
import YabaiUI
@testable import FeatureReaderCore

@MainActor struct ReaderLoopControlsTests {
    @Test func selectionKeepsThePictureAndItsLabelInOneTile() throws {
        for selected in [true, false] {
            let tile = LoopPageTile("2–3", selected: selected, action: {}) {
                Rectangle().frame(width: 89, height: LoopPageLayout.thumbHeight)
            }
            let image = try #require(ImageRenderer(content: tile).cgImage)
            #expect(image.width == 97)
            #expect(image.height == 93)
        }
    }

    @Test func pillAndDockRespectMinimumHitHeights() throws {
        let pill = ReaderZoomPill(position: "3 / 10", window: { .whole }, onWholePage: {})
        #expect(try #require(ImageRenderer(content: pill).cgImage).height == 48)
        for shown in [false, true] {
            let dock = LoopReaderBar {
                ReaderLoopDock(stripVisible: shown) {
                    Rectangle().frame(height: 102)
                } row: {
                    ReaderDockFinish(identifier: "finish", action: nil)
                }
            }.frame(width: 365)
            let image = try #require(ImageRenderer(content: dock).cgImage)
            #expect(image.height == (shown ? 158 : 56))
        }
    }

    #if os(macOS)
    @Test func pickerOpensOneRowAboveTheCurrentSpreadAndMirrorsOnlyTheGrid() async throws {
        for rtl in [false, true] {
            let model = StripProbe()
            let size = CGSize(width: 392, height: 852)
            let panel = ReaderPagesPanel(isOpen: true, ids: Array(0..<300), selectedPages: [150, 151], rightToLeft: rtl,
                slot: .init(sheetMaxHeight: 596, windowHeight: size.height), footer: "Page 151 of 300 · 50%",
                identifier: "pages", currentIdentifier: "current", onDismiss: {}, onSelect: { _ in }) { index in
                Rectangle().onGeometryChange(for: CGRect.self) { $0.frame(in: .scrollView) } action: {
                    model.frames[index] = $0
                }
            }
            let host = NSHostingView(rootView: panel.frame(width: size.width, height: size.height))
            let window = NSWindow(contentRect: CGRect(origin: .zero, size: size),
                                  styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = host
            window.orderFront(nil)
            defer { window.orderOut(nil); window.contentView = nil }
            for _ in 0..<50 {
                host.layoutSubtreeIfNeeded()
                if model.frames[147] != nil && model.frames[151] != nil { break }
                try await Task.sleep(for: .milliseconds(10))
            }
            let previous = try #require(model.frames[147])
            let first = try #require(model.frames[150])
            let second = try #require(model.frames[151])
            #expect(abs(previous.minY - 8) <= 1)
            #expect(abs(first.minY - previous.minY - 193) <= 1)
            #expect(first.width == 104)
            #expect(first.height == 156)
            #expect((first.midX > second.midX) == rtl)
            #expect(model.frames.count < 100)
        }
    }

    @Test func stripOpensOnTheSelectionAndFollowsLateWidthsInBothDirections() async throws {
        for reversed in [false, true] {
            let model = StripProbe()
            let host = NSHostingView(rootView: ProbeStrip(model: model, reversed: reversed))
            let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 360, height: 102),
                                  styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = host
            window.orderFront(nil)
            defer { window.orderOut(nil); window.contentView = nil }
            func checkCenter() async throws {
                for _ in 0..<50 {
                    host.layoutSubtreeIfNeeded()
                    if let frame = model.frames[model.page], abs(frame.midX - 180) <= 1,
                       abs(frame.width - model.width) <= 1 { break }
                    try await Task.sleep(for: .milliseconds(10))
                }
                let frame = try #require(model.frames[model.page])
                #expect(abs(frame.midX - 180) <= 1)
                #expect(abs(frame.width - model.width) <= 1)
                let neighbour = try #require(model.frames[model.page + 1])
                #expect((neighbour.midX < frame.midX) == reversed)
            }
            try await checkCenter()
            model.width = 121
            try await checkCenter()
            model.page = 730
            try await checkCenter()
            #expect(model.frames.count < 100)
        }
    }
    #endif
}

#if os(macOS)
import AppKit

@MainActor @Observable private final class StripProbe {
    var page = 500
    var width: CGFloat = 56
    @ObservationIgnored var frames: [Int: CGRect] = [:]
}

private struct ProbeStrip: View {
    let model: StripProbe
    let reversed: Bool
    var body: some View {
        ReaderPageStrip(ids: Array(0..<1000), selectedIndex: model.page, reversed: reversed, identifier: "strip") { index, selected in
            Rectangle().frame(width: selected ? model.width : 56, height: 93)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("strip")) } action: { model.frames[index] = $0 }
        }
        .frame(width: 360)
        .coordinateSpace(name: "strip")
        .environment(\._accessibilityReduceMotion, true)
    }
}
#endif
