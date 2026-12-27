import SwiftUI

/// The toast host lives above the tab scaffold and cannot see bottom safe-area insets.
package struct LoopDockHeight: PreferenceKey {
    package static let defaultValue: CGFloat = 0
    package static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

package extension View {
    /// A pinned action replaces the dock while editing. Report its actual height, including
    /// the insets around the button, so a save failure can't cover the retry action.
    func reserveToastClearance() -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(key: LoopDockHeight.self, value: proxy.size.height)
            }
        }
    }
}

struct LoopDock: View {
    @Binding var selection: AppTab
    @Environment(\.loopColors) private var colors
    @Environment(\.accessibilityReduceTransparency) private var opaque

    var body: some View {
        HStack(spacing: 0) {
            item(.library, "Library")
            item(.lists, "Lists")
            item(.journal, "Journal")
            item(.settings, "Settings")
            item(.search, "Search")
        }
        .padding(.horizontal, AppLayout.headingGap)
        .padding(.vertical, AppLayout.tinyGap)
        .background(colors.raised.opacity(opaque || colors.highContrast ? 1 : 0.88), in: Capsule())
        .background(.regularMaterial, in: Capsule())
        .overlay { Capsule().stroke(colors.hair).allowsHitTesting(false) }
        .frame(maxWidth: 312)
        .padding(.horizontal, AppLayout.gutter)
        .reserveToastClearance()
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }

    private func item(_ tab: AppTab, _ name: String) -> some View {
        Button {
            selection = tab
        } label: {
            AppIcon(tab.dockIcon, size: AppLayout.icon)
                .foregroundStyle(selection == tab ? colors.onBackground : colors.muted)
                .frame(maxWidth: .infinity, minHeight: AppLayout.iconTouchSize)
                .overlay(alignment: .bottom) {
                    if selection == tab {
                        Circle().fill(colors.action).frame(width: 4, height: 4)
                    }
                }
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel(name)
            .accessibilityIdentifier("loop-dock-\(tab.rawValue)")
            .accessibilityAddTraits(selection == tab ? .isSelected : [])
    }
}

public struct AppRailSource {
    let name: String
    let icon: AppIcons
    let selected: Bool
    let action: () -> Void

    public init(_ name: String, icon: AppIcons, selected: Bool, action: @escaping () -> Void) {
        self.name = name
        self.icon = icon
        self.selected = selected
        self.action = action
    }
}

extension EnvironmentValues {
    /// The rail stands beside the page and reaches up under the clock.
    @Entry package var loopRailVisible = false
}

struct LoopRail: View {
    @Binding var selection: AppTab
    let sources: [AppRailSource]
    @Environment(\.loopColors) private var colors

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: AppLayout.headingGap) {
                    if sources.isEmpty {
                        tab(.library, .CollectionsBookmark, "Library")
                    }
                    ForEach(sources, id: \.name) { source in
                        item(source.name, source.icon, selection == .library && source.selected, source.action)
                    }
                    Spacer(minLength: AppLayout.sectionGap)
                    tab(.search, .Search, "Search")
                    tab(.lists, .Checklist, "Lists")
                    tab(.journal, .Journal, "Journal")
                    tab(.settings, .Settings, "Settings")
                }
                .padding(.vertical, AppLayout.gridGap)
                .frame(minHeight: proxy.size.height)
            }.scrollIndicators(.hidden)
        }
        .frame(width: 92)
        .background(colors.background)
        .overlay(alignment: .trailing) { Rectangle().fill(colors.hair).frame(width: 1) }
        .accessibilityElement(children: .contain)
    }

    private func tab(_ tab: AppTab, _ icon: AppIcons, _ name: String) -> some View {
        item(name, icon, selection == tab) { selection = tab }
    }

    private func item(_ name: String, _ icon: AppIcons, _ selected: Bool, _ action: @escaping () -> Void) -> some View {
        AppCoverButton(name, action: action) {
            VStack(spacing: AppLayout.smallGap) {
                AppIcon(icon, size: AppLayout.icon)
                Text(name).loopText(LoopType.caption).multilineTextAlignment(.center)
            }
            .foregroundStyle(selected ? colors.onWash : colors.muted)
            .padding(.vertical, AppLayout.controlInset)
            .frame(maxWidth: .infinity, minHeight: AppLayout.iconTouchSize)
            .background(selected ? colors.wash : .clear)
            .overlay(alignment: .leading) {
                if selected { Capsule().fill(colors.action).frame(width: 3) }
            }
        }.accessibilityAddTraits(selected ? .isSelected : [])
    }
}
