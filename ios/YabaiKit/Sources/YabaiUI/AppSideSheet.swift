import SwiftUI
#if os(iOS)
import UIKit
#endif

public extension EnvironmentValues {
    @Entry var loopSheet = false
}

/// On iPhone a side sheet is always a system bottom sheet; no desktop-width branch.
public struct AppSideSheet<Body: View, PrimaryAction: View>: ViewModifier {
    let loop: Bool
    private let trailingOnTablet: Bool
    let sheet: AppSheet<Body, PrimaryAction>
    public init(isPresented: Binding<Bool>, title: String?, subtitle: String? = nil, height: AppSheetHeight = .full, scrollsContent: Bool = true, onBack: (() -> Void)? = nil, headerActions: AnyView? = nil, headerContent: AnyView? = nil,
                onDismiss: (() -> Void)? = nil, loop: Bool = false, trailingOnTablet: Bool = false,
                @ViewBuilder content: @escaping () -> Body,
                @ViewBuilder primaryAction: @escaping () -> PrimaryAction = { EmptyView() }) {
        self.loop = loop
        self.trailingOnTablet = trailingOnTablet
        sheet = AppSheet(isPresented: isPresented, title: title, subtitle: subtitle, height: height, scrollsContent: scrollsContent, onBack: onBack, headerActions: headerActions, headerContent: headerContent,
                         onDismiss: onDismiss, content: content, primaryAction: primaryAction)
    }
    public func body(content: Content) -> some View {
        #if os(iOS)
        // Keep the presentation host stable through rotation and window resizing.
        if trailingOnTablet && UIDevice.current.userInterfaceIdiom == .pad {
            content.fullScreenCover(isPresented: sheet.$isPresented, onDismiss: sheet.onDismiss) {
                AppDialogHost(onDismiss: { sheet.isPresented = false }) {
                    sheet.layout(trailingPanel: true)
                        .environment(\.loopSheet, loop)
                        .overlay { AppToastHost() }
                        .frame(maxWidth: 540)
                        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusSheet))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .presentationBackground(.clear)
            }
        } else {
            content.modifier(sheet).environment(\.loopSheet, loop)
        }
        #else
        content.modifier(sheet).environment(\.loopSheet, loop)
        #endif
    }
}
#Preview { KitPreview { AppSheetLayout(title: "Downloads", height: .halfToFull) { AppStatusPill("1 downloading", tone: .neutral).padding(AppLayout.inset) } } }
