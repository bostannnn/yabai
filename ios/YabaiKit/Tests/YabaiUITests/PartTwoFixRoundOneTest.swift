import SwiftUI
import Testing
#if os(macOS)
import AppKit
#endif
@testable import YabaiUI

@Suite(.serialized) @MainActor
struct PartTwoFixRoundOneTest {
    private let red = Color(.sRGB, red: 1, green: 0, blue: 0)
    private func render<V: View>(_ view: V, width: CGFloat, height: CGFloat? = nil) throws -> PartTwoRenderTest.Raster {
        let renderer = ImageRenderer(content: view.appTheme(DesignTokens.paper))
        renderer.scale = 1; renderer.proposedSize = .init(width: width, height: height)
        let image = try #require(renderer.cgImage)
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        try bytes.withUnsafeMutableBytes { data in
            let context = try #require(CGContext(data: data.baseAddress, width: image.width, height: image.height,
                bitsPerComponent: 8, bytesPerRow: image.width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        return .init(width: image.width, height: image.height, bytes: bytes)
    }

    // Invoke the ended callback of the installed SwiftUI long-press gesture, not the
    // stored onLongClick or the accessibility/menu action. No private API invocation.
    private func longPressCallbacks(in value: Any, depth: Int = 0) -> [(Bool) -> Void] {
        guard depth < 30 else { return [] }
        let mirror = Mirror(reflecting: value)
        if String(describing: type(of: value)).hasPrefix("_EndedGesture<LongPressGesture>") {
            func actions(_ value: Any) -> [(Bool) -> Void] {
                if let action = value as? (Bool) -> Void { return [action] }
                return Mirror(reflecting: value).children.flatMap { actions($0.value) }
            }
            return actions(value)
        }
        return mirror.children.flatMap { longPressCallbacks(in: $0.value, depth: depth + 1) }
    }
    @Test func longPressInvokesCallbackWithoutAnIntermediateMenu() throws {
        var calls = 0
        let row = AppListRow("Saga", line: "Reading list", onClick: {}, onLongClick: { calls += 1 }, cover: { Color.clear })
        let callbacks = longPressCallbacks(in: row.body)
        #expect(callbacks.count == 1)
        callbacks.first?(true)
        #expect(calls == 1)
        let nativeMenuRow = AppListRow("Saga", line: "Reading list", onClick: {}, onLongClick: { calls += 1 },
            cover: { Color.clear }, contextMenu: { Button("Open") {} })
        #expect(longPressCallbacks(in: nativeMenuRow.body).isEmpty)
        #if os(macOS)
        let host = NSHostingView(rootView: nativeMenuRow.appTheme(DesignTokens.paper))
        host.frame = CGRect(x: 0, y: 0, width: 300, height: 76)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        let event = try #require(NSEvent.mouseEvent(with: .rightMouseDown, location: CGPoint(x: 150, y: 38),
            modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        let target = try #require(host.hitTest(CGPoint(x: 150, y: 38)))
        let nativeMenu = target.menu(for: event)
        let menu = try #require(nativeMenu)
        #expect(menu.items.map(\.title) == ["Open"])
        #expect(calls == 1) // Opening the caller menu must not also invoke the fallback.
        #endif
    }

    @Test func outgoingToastActionRunsWithoutDismissingItsReplacement() throws {
        let calls = PartTwoBehaviorTest.Calls(), state = AppToastState()
        let first = AppToastMessage(text: "First", actionLabel: "Undo", onAction: { calls.actions += 1 }, onDismissed: { calls.dismissals += 1 })
        let second = AppToastMessage(text: "Second")
        state.show(first)
        let outgoing = try #require(state.current)
        let action = { state.performAction(outgoing) }
        state.show(second)
        action()
        #expect(calls.actions == 1)
        #expect(calls.dismissals == 1)
        #expect(state.current?.message.id == second.id)
    }

    @Test func tileRowsKeepTheirIntrinsicHeightUnderTallProposals() throws {
        let grid = AppTileGrid(tiles: [.init(key: "b", label: "Books", supporting: "1,474"),
                                      .init(key: "c", label: "Comics", supporting: "128")],
                               onTileClick: { _ in }, more: .init(key: "m", label: "4 more"))
        for height: CGFloat? in [nil, 100, 300] {
            #expect(try render(grid, width: 361, height: height).height == 56)
        }
    }

    @Test func disabledSettingsRowPreservesSurfaceAndCallerSlots() throws {
        func row(_ enabled: Bool) -> some View {
            AppSettingsRow("Source", enabled: enabled, selected: true,
                trailing: { red.frame(width: 20, height: 20) })
        }
        let enabled = try render(row(true), width: 300)
        let disabled = try render(row(false), width: 300)
        #expect(disabled.pixel(2, 2) == enabled.pixel(2, 2))
        #expect(disabled.pixel(275, 32) == [255, 0, 0, 255])
        #expect(disabled.bytes != enabled.bytes) // The owned text still fades.
    }

    @Test func disabledFormReplacesInheritedAlphaWithoutFadingOwnedControls() throws {
        let form = AppFormRow("Font", supportingText: "Supporting", enabled: false) { red.frame(height: 40) }
        let image = try render(form, width: 393)
        #expect(image.pixel(30, image.height - 20) == [255, 0, 0, 255])
        let enabled = try render(AppFormRow("Font", supportingText: "Supporting") { red.frame(height: 40) }, width: 393)
        // Supporting line keeps its own 0.7 alpha in both states.
        #expect(image.crop(CGRect(x: 20, y: 32, width: 200, height: 14)) == enabled.crop(CGRect(x: 20, y: 32, width: 200, height: 14)))
        let inherited = try render(AppFormRow("Font", enabled: false) { Rectangle().frame(height: 40) }
            .appContentColor(red.opacity(0.2)), width: 393)
        #expect(inherited.pixel(30, inherited.height - 20) == [107, 0, 0, 107])
        let segments = AppSegmentedRow {
            AppSegment("Small", selected: true, enabled: false) {}
            AppSegment("Large", selected: false, enabled: false) {}
        }
        let child = try render(segments, width: 353)
        let choice = try render(AppChoiceRow("Size", options: ["Small", "Large"], selected: "Small",
            onSelected: { _ in }, optionLabel: { $0 }, enabled: false), width: 393)
        #expect(choice.crop(CGRect(x: 20, y: choice.height - 6 - child.height, width: child.width, height: child.height)) == child.bytes)
    }

    #if os(macOS)
    private final class Frames { var widths: [CGFloat] = [] }
    @Test func anchoredCardStartsItsOwnEntrance() async throws {
        let log = Frames()
        let view = AppAnchoredCard(anchor: CGRect(x: 150, y: 100, width: 40, height: 20), onDismissRequest: {}) {
            Color.clear.frame(width: 100, height: 60)
                .onGeometryChange(for: CGFloat.self) { ($0.frame(in: .global).width * 10).rounded() / 10 } action: { log.widths.append($0) }
        }.appTheme(DesignTokens.paper)
            .environment(\._accessibilityReduceMotion, false)
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        // Other render suites share the main actor during a full run. Wait for the
        // observed endpoint, not 400 ms of wall time that may contain no frames.
        let deadline = ContinuousClock.now.advanced(by: .seconds(2))
        while abs((log.widths.last ?? 0) - 100) >= 0.2 && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(16))
            host.layoutSubtreeIfNeeded()
        }
        #expect(log.widths.first == 96)
        #expect(log.widths.contains { $0 > 96 && $0 < 100 })
        #expect(abs((log.widths.last ?? 0) - 100) < 0.2)
        let source = try componentSource("AppAnchoredCard")
        #expect(source.contains(".animation(reduceMotion ? nil : AppMotion.effects, value: entered)"))
        #expect(source.contains(".animation(reduceMotion ? nil : AppMotion.spatial, value: entered)"))
    }
    #endif

    @Test func panelTransitionUsesPanelSizedOffsetsAndSeparateSprings() throws {
        // As in the review: production geometry plus the transition wiring, not a
        // claim of sampled animation frames or phone gesture coverage.
        let portrait = appFloatingPanelFrame(container: CGSize(width: 393, height: 852), contentHeight: 280)
        #expect(portrait == CGRect(x: 0, y: 572, width: 393, height: 280))
        #expect(appFloatingPanelFrame(container: CGSize(width: 852, height: 393), contentHeight: 280, topBarInset: 64)
                == CGRect(x: 492, y: 64, width: 360, height: 329))
        let source = try componentSource("AppFloatingPanel")
        #expect(!source.contains(".move(edge:"))
        #expect(source.contains(".opacity.animation(AppMotion.effects)"))
        #expect(source.contains(".animation(AppMotion.spatial)"))
        // Exercise the actual transition modifier at its endpoints and halfway.
        for (bottom, size, offset) in [(true, CGSize(width: 393, height: 280), CGSize(width: 0, height: 93)),
                                       (false, CGSize(width: 360, height: 329), CGSize(width: 28, height: 0))] {
            for progress: CGFloat in [0, 0.5, 1] {
                let transform = FloatingPanelOffset(progress: progress, bottom: bottom).effectValue(size: size)
                #expect(transform.m31 == offset.width * progress)
                #expect(transform.m32 == offset.height * progress)
            }
        }
    }
    private func componentSource(_ name: String) throws -> String {
        try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Sources/YabaiUI/\(name).swift"), encoding: .utf8)
    }

}
