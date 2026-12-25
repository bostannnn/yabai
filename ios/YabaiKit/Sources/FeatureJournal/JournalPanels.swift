import SwiftUI
import YabaiUI

struct JournalHeading<Trailing: View>: View {
    @Environment(\.journalColors) private var colors
    @Environment(\.dynamicTypeSize) private var type
    let title: String
    var value: String? = nil
    var count: Int? = nil
    var line: String? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.smallGap))
            : AnyLayout(HStackLayout(spacing: AppLayout.headingGap))
        layout {
            VStack(alignment: .leading, spacing: .zero) {
                let figure = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: .zero))
                    : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: AppLayout.headingGap))
                figure {
                    if let value {
                        Text(value).journalText(AppJournalTypography.figure)
                            .lineLimit(1).minimumScaleFactor(0.4).layoutPriority(1)
                        Text(title).journalText(AppJournalTypography.figureLabel)
                    } else {
                        Text(title).journalText(AppJournalTypography.pageTitle)
                        if let count {
                            Text(String(count)).journalText(AppMaterialTypography.titleSmall).foregroundStyle(colors.muted)
                        }
                    }
                }.foregroundStyle(value == nil ? colors.onBackground : colors.action)
                    .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
                if let line { Text(line).journalText(AppMaterialTypography.bodyMedium).foregroundStyle(colors.muted) }
            }.frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
    }
}

struct JournalLink: View {
    @Environment(\.journalColors) private var colors
    let text: String
    let label: String
    let action: () -> Void
    var body: some View {
        AppCoverButton(label, action: action) {
            HStack(spacing: .zero) {
                Text(text).journalText(AppJournalTypography.tile)
                AppIcon(.KeyboardArrowRight, size: AppLayout.smallIcon)
            }.foregroundStyle(colors.onBackground).frame(minHeight: AppLayout.iconTouchSize)
        }
    }
}

struct JournalWaitingPanel: View {
    let title: String
    let message: String
    let action: (String, () -> Void)?

    var body: some View {
        AppJournalPanel(.time) { colors in
            Group {
                if let (label, perform) = action {
                    AppEmptyState(title, body: message, drawing: { AppJournalWaitingHours() }) {
                        AppButton(label, containerColor: colors.action, contentColor: colors.onAction, action: perform)
                    }
                } else {
                    AppEmptyState(title, body: message, drawing: { AppJournalWaitingHours() })
                }
            }
            // The kit reads onSurfaceVariant directly. Keep it light even on a Paper page.
            .transformEnvironment(\.appTheme) { if !colors.highContrast { $0 = DesignTokens.graphite } }
        }
    }
}
