import SwiftUI

/// The iPhone's separate native toolbar controls. A pushed page sets title; Back belongs to NavigationStack.
/// The solid container slot supports Lists' selection state, as ThemedTopBarContainer does.
public struct AppTopBar<Leading: View, Actions: View>: ViewModifier {
    @Environment(\.appTheme) private var theme
    let title: String?; let surfaceVisible: Bool; let containerColor: AppColorToken?
    let leading: Leading; let actions: Actions
    public init(title: String? = nil, surfaceVisible: Bool = false, containerColor: AppColorToken? = nil,
                @ViewBuilder leading: () -> Leading = { EmptyView() }, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.title = title; self.surfaceVisible = surfaceVisible; self.containerColor = containerColor
        self.leading = leading(); self.actions = actions()
    }
    public func body(content: Content) -> some View {
        #if os(iOS)
        if surfaceVisible && title == nil && Leading.self == EmptyView.self && Actions.self == EmptyView.self {
            // A root without controls needs only the strip behind the clock. Keep the bottom edge scrollable.
            content.toolbar(.hidden, for: .navigationBar)
                .scrollEdgeEffectHidden(true, for: .top)
                .overlay(alignment: .top) {
                    GeometryReader { proxy in
                        theme.colors[.appBackground].color
                            .frame(height: proxy.safeAreaInsets.top)
                            .offset(y: -proxy.safeAreaInsets.top)
                    }
                    .allowsHitTesting(false).accessibilityHidden(true)
                }
        } else {
            content.navigationTitle(title ?? "").navigationBarTitleDisplayMode(.inline)
                .scrollEdgeEffectStyle(.soft, for: .top)
                .toolbar {
                    ToolbarItemGroup(placement: .topBarLeading) { leading }
                    ToolbarItemGroup(placement: .topBarTrailing) { actions }
                }
                .toolbarBackground(containerColor.map { theme.colors[$0].color } ?? theme.colors[.background].color, for: .navigationBar)
                .toolbarBackground(containerColor == nil ? .automatic : .visible, for: .navigationBar)
        }
        #else
        content.navigationTitle(title ?? "").toolbar {
            ToolbarItemGroup(placement: .navigation) { leading }
            ToolbarItemGroup(placement: .primaryAction) { actions }
        }
        #endif
    }
}
public extension View {
    func appTopBar<Leading: View, Actions: View>(title: String? = nil, surfaceVisible: Bool = false,
                                                containerColor: AppColorToken? = nil,
                                                @ViewBuilder leading: () -> Leading = { EmptyView() },
                                                @ViewBuilder actions: () -> Actions = { EmptyView() }) -> some View {
        modifier(AppTopBar(title: title, surfaceVisible: surfaceVisible, containerColor: containerColor, leading: leading, actions: actions))
    }
}
#Preview { KitPreview { NavigationStack { AppScreenHost { Text("Your lists") }.appTopBar(actions: { AppIconButton(.Add, label: "New list") {} }) } } }
