import SwiftUI

extension EnvironmentValues {
    @Entry var loopSheet = false
}

/// On iPhone a side sheet is always a system bottom sheet; no desktop-width branch.
public struct AppSideSheet<Body: View, PrimaryAction: View>: ViewModifier {
    let loop: Bool
    let sheet: AppSheet<Body, PrimaryAction>
    public init(isPresented: Binding<Bool>, title: String?, subtitle: String? = nil, height: AppSheetHeight = .full, scrollsContent: Bool = true, onBack: (() -> Void)? = nil, headerActions: AnyView? = nil, headerContent: AnyView? = nil,
                onDismiss: (() -> Void)? = nil, loop: Bool = false, @ViewBuilder content: @escaping () -> Body,
                @ViewBuilder primaryAction: @escaping () -> PrimaryAction = { EmptyView() }) {
        self.loop = loop
        sheet = AppSheet(isPresented: isPresented, title: title, subtitle: subtitle, height: height, scrollsContent: scrollsContent, onBack: onBack, headerActions: headerActions, headerContent: headerContent,
                         onDismiss: onDismiss, content: content, primaryAction: primaryAction)
    }
    public func body(content: Content) -> some View { content.modifier(sheet).environment(\.loopSheet, loop) }
}
#Preview { KitPreview { AppSheetLayout(title: "Downloads", height: .halfToFull) { AppStatusPill("1 downloading", tone: .neutral).padding(AppLayout.inset) } } }
