#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct AppContentSheetRound2Tests {
    @Test func shortSheetKeepsIntrinsicHeight() async throws {
        let intrinsic = NSHostingView(rootView: VStack(spacing: 0) {
            AppPanelHeader("Short", onClose: {})
            Text("One choice").frame(height: 40)
        }.frame(width: 375).appTheme(DesignTokens.graphite)).fittingSize.height
        let geometry = ContentSheetGeometry()
        let host = NSHostingView(rootView: AppSheetLayout(title: "Short", height: .content) {
            Text("One choice").frame(height: 40)
        }.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { geometry.height = $0 }
            .frame(width: 375, height: 667, alignment: .top).appTheme(DesignTokens.graphite))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 375, height: 667), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host; window.orderFront(nil)
        defer { window.orderOut(nil); window.contentView = nil }
        for _ in 0..<100 {
            host.layoutSubtreeIfNeeded()
            if abs(geometry.height - intrinsic) < 1 { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(abs(geometry.height - intrinsic) < 1)
        #expect(geometry.height < 667)
        print("Short sheet: height=\(geometry.height), intrinsic=\(intrinsic)")
    }
}
@MainActor @Observable private final class ContentSheetGeometry { var height: CGFloat = 0 }
#endif
