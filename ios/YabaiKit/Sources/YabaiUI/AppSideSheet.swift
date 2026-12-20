import SwiftUI

public extension EnvironmentValues {
    @Entry var loopSheet = false
}

/// The same adaptive surface presents a compact sheet or a side panel.
public struct AppSideSheet<Body: View, PrimaryAction: View>: ViewModifier {
    let sheet: AppSheet<Body, PrimaryAction>
    public init(isPresented: Binding<Bool>, title: String?, subtitle: String? = nil, height: AppSheetHeight = .full, scrollsContent: Bool = true, onBack: (() -> Void)? = nil, headerActions: AnyView? = nil, headerContent: AnyView? = nil,
                onDismiss: (() -> Void)? = nil, loop: Bool = false, trailingOnTablet: Bool = false,
                @ViewBuilder content: @escaping () -> Body,
                @ViewBuilder primaryAction: @escaping () -> PrimaryAction = { EmptyView() }) {
        var sheet = AppSheet(isPresented: isPresented, title: title, subtitle: subtitle, height: height, scrollsContent: scrollsContent, onBack: onBack, headerActions: headerActions, headerContent: headerContent,
                         onDismiss: onDismiss, content: content, primaryAction: primaryAction)
        if trailingOnTablet { sheet.width = 540 }
        self.sheet = sheet
    }

    public func body(content: Content) -> some View { content.modifier(sheet) }
}
#Preview { KitPreview { AppSheetLayout(title: "Downloads", height: .halfToFull) { AppStatusPill("1 downloading", tone: .neutral).padding(AppLayout.inset) } } }
