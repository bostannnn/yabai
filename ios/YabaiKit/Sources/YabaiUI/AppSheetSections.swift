import SwiftUI

public struct AppSheetLabel: View {
    @Environment(\.loopColors) private var loop
    @Environment(\.dynamicTypeSize) private var size
    private let text: String
    private let value, more: String?
    private let horizontalInset: CGFloat
    private let onMore: () -> Void

    public init(_ text: String, value: String? = nil, horizontalInset: CGFloat = AppLayout.inset,
                more: String? = nil, onMore: @escaping () -> Void = {}) {
        self.text = text
        self.value = value
        self.horizontalInset = horizontalInset
        self.more = more
        self.onMore = onMore
    }

    public var body: some View {
        let reach = more == nil || size.isAccessibilitySize ? 0 : AppLayout.headingGap
        let layout = size.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.tinyGap))
            : AnyLayout(HStackLayout(alignment: more == nil ? .firstTextBaseline : .center, spacing: AppLayout.headingGap))
        layout {
            Text(text).loopText(DesignTokens.Typography.sheetLabel).foregroundStyle(loop.onBackground)
                .frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
            if let more {
                AppCoverButton("\(more), \(text)", action: onMore) {
                    HStack(spacing: AppLayout.smallGap) {
                        Text(more).loopText(LoopControlType.label.adjusted(weight: AppWeight.strong))
                        LoopGlyph("right", size: LoopFacetDefaults.check).flipsForRightToLeftLayoutDirection(true)
                    }
                    .foregroundStyle(loop.action)
                    .padding(.horizontal, reach)
                    .frame(minWidth: AppLayout.minimumTouch, minHeight: AppLayout.minimumTouch)
                }
            } else if let value {
                Text(value).loopText(LoopControlType.label).foregroundStyle(loop.muted)
            }
        }
        .padding(.leading, horizontalInset)
        .padding(.trailing, max(0, horizontalInset - reach))
        .padding(.top, more == nil ? AppLayout.sheetLabelTop : AppLayout.smallGap)
        .padding(.bottom, more == nil ? AppLayout.headingGap : 0)
    }
}

public struct AppSheetDivider: View {
    public init() {}
    public var body: some View { AppDivider().padding(.horizontal, AppLayout.inset) }
}
public struct AppSheetSectionEnd: View {
    public init() {}
    public var body: some View { Spacer(minLength: 0).frame(height: AppLayout.gridGap) }
}
#Preview { KitPreview { AppSheetLabel("Pages", value: "150–300"); AppSheetDivider(); AppSheetLabel("Format"); AppSheetSectionEnd() } }
