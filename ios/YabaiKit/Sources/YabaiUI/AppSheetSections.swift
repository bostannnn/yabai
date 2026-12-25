import SwiftUI

public struct AppSheetLabel: View {
    @Environment(\.loopColors) private var loop
    let text: String; let value: String?; let horizontalInset: CGFloat
    public init(_ text: String, value: String? = nil, horizontalInset: CGFloat = AppLayout.inset) {
        self.text = text; self.value = value; self.horizontalInset = horizontalInset
    }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: AppLayout.headingGap) {
            Text(text).appTextStyle(DesignTokens.Typography.sheetLabel).foregroundStyle(loop.onBackground)
                .frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
            if let value { Text(value).appTextStyle(AppTypography.chip).foregroundStyle(loop.action) }
        }.lineLimit(1).padding(.horizontal, horizontalInset).padding(.top, AppLayout.sheetLabelTop).padding(.bottom, AppLayout.headingGap)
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
