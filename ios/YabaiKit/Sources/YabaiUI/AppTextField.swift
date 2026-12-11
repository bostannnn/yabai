import SwiftUI

public struct AppTextField<Leading: View, Trailing: View>: View {
    @Binding var value: String
    let focusRequest: Bool; let contentColor: Color?; let labelBackground: Color?
    let label: String; let placeholder: String; let supportingText: String?
    let enabled: Bool; let readOnly: Bool; let isError: Bool; let secure: Bool
    let singleLine: Bool; let minLines: Int; let maxLines: Int; let onSubmit: () -> Void
    let onFocusChanged: (Bool) -> Void; let numeric: Bool
    let leading: Leading; let trailing: Trailing
    @Environment(\.appTheme) private var theme
    @FocusState private var focused: Bool
    public init(_ label: String, value: Binding<String>, placeholder: String = "", supportingText: String? = nil,
                enabled: Bool = true, readOnly: Bool = false, isError: Bool = false, secure: Bool = false,
                focusRequest: Bool = false, contentColor: Color? = nil, labelBackground: Color? = nil,
                numeric: Bool = false, onFocusChanged: @escaping (Bool) -> Void = { _ in }, singleLine: Bool = false, minLines: Int = 1, maxLines: Int = Int.max, onSubmit: @escaping () -> Void = {},
                @ViewBuilder leading: () -> Leading = { EmptyView() }, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.focusRequest = focusRequest; self.contentColor = contentColor; self.labelBackground = labelBackground
        _value = value; self.label = label; self.placeholder = placeholder; self.supportingText = supportingText
        self.enabled = enabled; self.readOnly = readOnly; self.isError = isError; self.secure = secure
        self.singleLine = singleLine; self.minLines = max(1, minLines); self.maxLines = max(maxLines, max(1, minLines))
        self.numeric = numeric; self.onFocusChanged = onFocusChanged; self.onSubmit = onSubmit; self.leading = leading(); self.trailing = trailing()
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: AppLayout.smallGap) {
            HStack(spacing: AppLayout.headingGap) {
                leading
                Group {
                        if readOnly { Text(value.isEmpty ? placeholder : value).textSelection(.enabled) }
                        else if secure { SecureField(placeholder, text: $value) }
                        else { TextField(placeholder, text: $value, axis: singleLine ? .horizontal : .vertical).lineLimit(singleLine ? 1...1 : minLines...maxLines) }
                }.textFieldStyle(.plain).appTextStyle(DesignTokens.Typography.bodyLarge).focused($focused)
                    .accessibilityLabel(label).onSubmit { onSubmit(); if numeric { focused = false } }
                    #if os(iOS)
                    .keyboardType(numeric ? .numberPad : .default)
                    #endif
                trailing
            }.padding(.horizontal, AppLayout.gridGap).padding(.vertical, AppLayout.headingGap)
                .frame(height: singleLine || secure ? AppLayout.fieldHeight : nil)
                .frame(minHeight: AppLayout.fieldHeight)
                .overlay { RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl).stroke(theme.colors[isError ? .error : (focused ? .primary : .outline)].color, lineWidth: AppLayout.hairline) }
                .overlay(alignment: .topLeading) {
                    if !label.isEmpty {
                        Text(label).appTextStyle(DesignTokens.Typography.bodySmall)
                            .foregroundStyle(isError ? theme.colors.error.color : contentColor?.opacity(0.74) ?? theme.colors.onSurfaceVariant.color)
                            .padding(.horizontal, AppLayout.smallGap).background(labelBackground ?? theme.colors[.surface].color)
                            .offset(x: AppLayout.controlInset, y: -AppLayout.headingGap).accessibilityHidden(true)
                    }
                }
            if let supportingText { Text(supportingText).appTextStyle(DesignTokens.Typography.bodySmall).foregroundStyle(isError ? theme.colors.error.color : contentColor?.opacity(0.74) ?? theme.colors.onSurfaceVariant.color) }
        }.onChange(of: focused) { _, value in onFocusChanged(value) }
        .task(id: focusRequest) { if focusRequest { focused = true } }
        .foregroundStyle(contentColor ?? theme.colors[.onSurface].color).disabled(!enabled).opacity(enabled ? 1 : AppLayout.disabledAlpha)
    }
}
#Preview { KitPreview { AppTextField("Server", value: .constant("https://books.example")); AppTextField("Name", value: .constant(""), supportingText: "Required", isError: true) } }
