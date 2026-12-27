import SwiftUI

/// Loop flow typography, in logical points. Each use in a view scales for Dynamic Type.
package enum LoopControlType {
    static func style(_ size: CGFloat, _ weight: Int, _ tracking: CGFloat) -> AppTextStyle {
        AppTextStyle(size: size, lineHeight: size * 1.38, weight: weight,
                     letterSpacingEm: tracking / size, family: .sans, group: "Loop")
    }
    package static let headerLink = style(15, 690, -0.8)
    package static let heading = style(21, 780, -0.8)
    package static let row = style(16, 690, -0.36)
    package static let hint = style(15, 540, -0.24)
    package static let caption = style(13, 540, -0.3)
    package static let label = style(14, 670, -0.3)
    package static let action = style(16, AppWeight.heavy, -0.42)
    package static let minor = style(16, 690, -0.42)
    package static let field = style(18, 540, -0.24)
    package static let description = style(16, 540, -0.24).adjusted(lineHeight: 24)
    package static let command = style(14, 680, -0.25)
    package static let inset: CGFloat = 22
}

/// The visible disc is 36pt wide within a 44pt target.
package struct LoopRoundButton: View {
    @Environment(\.loopColors) private var colors
    let icon: String
    let label: String
    let showsDisc: Bool
    let action: () -> Void
    package init(_ icon: String, label: String, showsDisc: Bool = true, action: @escaping () -> Void) {
        self.icon = icon
        self.label = label
        self.showsDisc = showsDisc
        self.action = action
    }

    package var body: some View {
        Button(action: action) {
            LoopGlyph(icon, size: icon == "close" ? 17 : 21)
                .frame(width: 36, height: 36)
                .background(showsDisc ? colors.soft : .clear, in: Circle())
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }.buttonStyle(AppPress(contentColor: colors.onBackground)).accessibilityLabel(label)
    }
}

package struct LoopMenuLink: View {
    @Environment(\.loopColors) private var colors
    let title: String
    let key: String
    let supporting: String?
    let enabled: Bool
    let action: () -> Void
    package init(_ title: String, key: String, supporting: String? = nil,
                 enabled: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.key = key
        self.supporting = supporting
        self.enabled = enabled
        self.action = action
    }
    package var body: some View {
        Button(action: action) {
            HStack(spacing: 13) {
                LoopGlyph(key).foregroundStyle(colors.action).frame(width: 29)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).loopText(LoopControlType.row)
                    if let supporting { Text(supporting).loopText(LoopControlType.caption).foregroundStyle(colors.muted) }
                }.frame(maxWidth: .infinity, alignment: .leading)
                LoopGlyph("right", size: 16).foregroundStyle(colors.muted.opacity(0.68))
            }.multilineTextAlignment(.leading)
                .padding(.vertical, 12).frame(minHeight: 56).contentShape(Rectangle())
        }
        .buttonStyle(AppPress(contentColor: colors.onBackground))
        .disabled(!enabled).accessibilityLabel(title).accessibilityValue(supporting ?? "")
    }
}

package struct LoopFooterButton: View {
    @Environment(\.loopColors) private var colors
    let title: String
    let icon: String?
    let action: () -> Void
    package init(_ title: String, icon: String? = "check", action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }
    package var body: some View {
        AppButton(height: 52, action: action) {
            HStack(spacing: 10) {
                Text(title).loopText(LoopControlType.action)
                if let icon { LoopGlyph(icon, size: 19, stroke: 2.1) }
            }
        }
        .environment(\.appButtonFullWidth, true)
    }
}

/// Gallery entry point for the same surface used by live presentations.
package struct LoopFlowPanel<Body: View, Footer: View>: View {
    let title: String
    let dismiss: () -> Void
    let panel: Body
    let footer: Footer
    let visible: Bool

    package init(_ title: String, visible: Bool, dismiss: @escaping () -> Void,
                 @ViewBuilder panel: () -> Body, @ViewBuilder footer: () -> Footer = { EmptyView() }) {
        self.visible = visible
        self.title = title; self.dismiss = dismiss; self.panel = panel(); self.footer = footer()
    }

    package var body: some View {
        AppSheetSurface(visible: visible, height: .content, dismiss: dismiss) {
            AppPanelHeader(title, onClose: dismiss)
            ViewThatFits(in: .vertical) {
                panel.fixedSize(horizontal: false, vertical: true)
                ScrollView { panel }
            }.padding(.horizontal, LoopControlType.inset)
            if Footer.self != EmptyView.self {
                footer.padding(.horizontal, LoopControlType.inset).padding(.vertical, 13)
            }
        }
    }
}

package extension View {
    func loopMenuSheet<Panel: View>(
        _ title: String, isPresented: Binding<Bool>, onDismiss: @escaping () -> Void,
        @ViewBuilder panel: @escaping () -> Panel
    ) -> some View {
        appSheet(isPresented: isPresented, title: title, height: .content, onDismiss: onDismiss) {
            panel().padding(.horizontal, LoopControlType.inset)
        }
    }
}
