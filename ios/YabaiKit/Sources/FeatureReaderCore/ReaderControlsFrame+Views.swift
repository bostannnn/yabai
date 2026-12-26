import SwiftUI
import YabaiUI

package enum ReaderPanelKind: Sendable { case none, pages, settings }

package func readerDockBottom(_ safeArea: ReaderFrameInsets) -> CGFloat {
    max(LoopReaderLayout.dockOffset, safeArea.bottom - LoopReaderLayout.safeOverlap)
}

extension View {
    func readerBarTheme(_ dark: Bool) -> some View {
        transformEnvironment(\.appTheme) { if dark { $0 = $0.overDarkPages } }
            .transformEnvironment(\.colorScheme) { if dark { $0 = .dark } }
    }
}

package struct ReaderControlsFrame<Header: View, Dock: View, Panels: View>: View {
    @Environment(\.readerDockReach) private var reach
    @State private var dockHeight = LoopReaderLayout.barHeight
    private let panel: ReaderPanelKind
    private let landscape: Bool
    private let safeArea: ReaderFrameInsets
    private let darkBars: Bool
    private let header: Header
    private let dock: Dock
    private let panels: (ReaderPanelSlot) -> Panels

    package init(panel: ReaderPanelKind, landscape: Bool, safeArea: ReaderFrameInsets, darkBars: Bool = false,
                 @ViewBuilder header: () -> Header, @ViewBuilder dock: () -> Dock,
                 @ViewBuilder panels: @escaping (ReaderPanelSlot) -> Panels) {
        self.panel = panel
        self.landscape = landscape
        self.safeArea = safeArea
        self.darkBars = darkBars
        self.header = header()
        self.dock = dock()
        self.panels = panels
    }

    package var body: some View {
        GeometryReader { proxy in
            let height = proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom
            let slot = readerChromeGeometry(window: .init(width: proxy.size.width, height: height),
                safeArea: safeArea, dockHeight: dockHeight, panelOpen: panel != .none).slot
            let top = landscape ? LoopReaderLayout.gutter : max(LoopReaderLayout.headerOffset, safeArea.top - LoopReaderLayout.safeOverlap)
            let bottom = readerDockBottom(safeArea)
            ZStack {
                if panel != .settings {
                    VStack(spacing: ReaderChromeDefaults.noGap) {
                        LoopReaderBar { header }.readerBarHitArea()
                        Spacer(minLength: ReaderChromeDefaults.noGap)
                        LoopReaderBar { dock }.readerBarHitArea()
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { dockHeight = $0 }
                    }
                    .readerBarTheme(darkBars)
                    // No accessibility group around the bars: they reach past the safe area, and there
                    // a touch of VoiceOver finds a native scroll view below instead of a whole group.
                    .padding(.horizontal, LoopReaderLayout.gutter)
                    .padding(.top, top - proxy.safeAreaInsets.top)
                    .padding(.bottom, bottom - proxy.safeAreaInsets.bottom)
                    .accessibilityHidden(panel == .pages)
                    .allowsHitTesting(panel == .none)
                    // Flush the old accessibility bounds on rotation, leaving the panel mounted.
                    .id(proxy.size.width)
                }
                panels(slot)
            }
            .onChange(of: panel == .none ? dockHeight + bottom : 0, initial: true) { _, value in
                reach?.value = value
            }
        }
        .onDisappear { reach?.value = 0 }
    }
}

/// Place in ImmersiveReaderOverlay's sheet slot so the pill survives a change of bar visibility.
package struct ReaderZoomPillPlace<Pill: View>: View {
    @Environment(\.readerDockReach) private var reach
    @Environment(\.accessibilityReduceMotion) private var reduced
    private let barsVisible: Bool
    private let safeArea: ReaderFrameInsets
    private let darkBars: Bool
    private let pill: Pill

    package init(barsVisible: Bool, safeArea: ReaderFrameInsets, darkBars: Bool = false, @ViewBuilder pill: () -> Pill) {
        self.barsVisible = barsVisible
        self.safeArea = safeArea
        self.darkBars = darkBars
        self.pill = pill()
    }

    package var body: some View {
        let bottom = readerDockBottom(safeArea)
        let dock = max(reach?.value ?? 0, bottom + LoopReaderLayout.barHeight)
        let inset = barsVisible ? dock + LoopReaderLayout.gutter : bottom
        GeometryReader { proxy in
            pill.readerBarTheme(darkBars)
                .padding(.horizontal, LoopReaderLayout.gutter)
                .padding(.bottom, inset - proxy.safeAreaInsets.bottom)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .animation(reduced ? nil : AppMotion.spatial, value: inset)
        }
    }
}
