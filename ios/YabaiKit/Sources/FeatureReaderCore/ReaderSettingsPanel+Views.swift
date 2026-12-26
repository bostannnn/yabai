import SwiftUI
import YabaiUI

package extension ReaderPanelSlot {
    /// Keep the tabs stationary. Only the body scrolls when the viewport is short.
    func settings(for type: DynamicTypeSize) -> ReaderPanelSlot {
        guard let height = windowHeight else { return self }
        let preferred = type > .large ? height * ReaderChromeDefaults.sheetHeightFraction
            : min(LoopPageLayout.settingsLimit, height * LoopPageLayout.settingsFraction)
        return .init(sheetMaxHeight: min(sheetMaxHeight, preferred), topBarInset: topBarInset, windowHeight: height)
    }
}

package struct ReaderSettingsHeader: View {
    let identifier: String
    let onDone: () -> Void

    package init(identifier: String, onDone: @escaping () -> Void) {
        self.identifier = identifier
        self.onDone = onDone
    }

    package var body: some View {
        AppPanelHeader("Reading settings", actions: {
            ReaderSettingsDone(action: onDone).accessibilityIdentifier(identifier)
        }).environment(\.loopSheet, true)
    }
}

package struct ReaderSettingsDone: View {
    @Environment(\.loopColors) private var colors
    let action: () -> Void
    package init(action: @escaping () -> Void) { self.action = action }
    package var body: some View {
        AppCoverButton("Done", action: action) {
            HStack(spacing: AppLayout.countGap) {
                Text("Done").loopText(LoopControlType.headerLink)
                LoopGlyph("check", size: AppLayout.smallIcon)
            }.frame(minHeight: AppLayout.menuItemHeight).foregroundStyle(colors.action)
        }
    }
}

package struct ReaderSettingsTabs<Tab: Hashable>: View {
    let labels: [(Tab, String)]
    let selected: Tab
    let onSelected: (Tab) -> Void

    package init(_ labels: [(Tab, String)], selected: Tab, onSelected: @escaping (Tab) -> Void) {
        self.labels = labels
        self.selected = selected
        self.onSelected = onSelected
    }

    package var body: some View {
        ViewThatFits(in: .horizontal) {
            tabs
            ScrollView(.horizontal, showsIndicators: false) { tabs.fixedSize(horizontal: true, vertical: false) }
        }.loopReaderTabs().padding(.horizontal, LoopControlType.inset)
        AppDivider().padding(.horizontal, LoopControlType.inset)
    }

    private var tabs: some View {
        HStack(spacing: AppLayout.headingGap) {
            ForEach(labels, id: \.0) { tab, label in
                if tab != labels.first?.0 { Spacer(minLength: AppLayout.headingGap) }
                LoopViewTab(label, selected: selected == tab) { onSelected(tab) }.fixedSize()
            }
        }
    }
}

package struct ReaderChoiceLabel: View {
    @Environment(\.loopColors) private var colors
    let title: String
    package init(_ title: String) { self.title = title }

    package var body: some View {
        Text(title).loopText(LoopControlType.label).foregroundStyle(colors.muted).accessibilityAddTraits(.isHeader)
    }
}

package struct ReaderIconOption: View {
    @Environment(\.loopColors) private var colors
    let label, icon: String
    let selected: Bool
    let action: () -> Void

    package init(label: String, icon: String, selected: Bool, action: @escaping () -> Void) {
        self.label = label
        self.icon = icon
        self.selected = selected
        self.action = action
    }

    package var body: some View {
        AppCoverButton(label, action: action) {
            HStack(spacing: AppLayout.countGap) {
                LoopGlyph(icon, size: AppLayout.smallIcon)
                Text(label).loopText(LoopControlType.label)
            }
            .frame(maxWidth: .infinity, minHeight: AppLayout.iconTouchSize)
            .foregroundStyle(selected ? colors.action : colors.onBackground)
            .background(ReaderOptionBackground(active: selected, turn: true))
        }.accessibilityAddTraits(selected ? .isSelected : [])
    }
}

package struct ReaderDiagramOption: View {
    @Environment(\.loopColors) private var colors
    let label: String
    let drawing: String
    let selected: Bool
    let action: () -> Void
    package init(label: String, drawing: String, selected: Bool, action: @escaping () -> Void) {
        self.label = label
        self.drawing = drawing
        self.selected = selected
        self.action = action
    }

    package var body: some View {
        AppCoverButton(label, action: action) {
            VStack(spacing: AppLayout.countGap) {
                if let path = try? SVGPathParser.parse(drawing) {
                    path.applying(LoopPageLayout.diagramScale)
                        .stroke(style: LoopPageLayout.diagramStroke)
                        .frame(width: LoopPageLayout.diagramSize.width, height: LoopPageLayout.diagramSize.height).accessibilityHidden(true)
                }
                Text(label).loopText(LoopReaderTypography.caption)
            }
            .foregroundStyle(selected ? colors.action : colors.muted)
            .padding(.vertical, AppLayout.headingGap)
            .frame(maxWidth: .infinity, minHeight: LoopPageLayout.diagramHeight)
            .background(ReaderOptionBackground(active: selected, turn: false))
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct ReaderOptionBackground: View {
    @Environment(\.loopColors) private var colors
    let active: Bool
    let turn: Bool
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl)
        shape.fill(active ? colors.wash : colors.soft.opacity(turn ? 1 : 0))
            .overlay {
                if active || colors.highContrast {
                    shape.strokeBorder(active ? colors.edge : colors.hair, lineWidth: colors.highContrast ? AppLayout.progressRingWidth : AppLayout.hairline)
                }
            }
    }
}
