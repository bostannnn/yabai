import SwiftUI

/// A single-line editable title with a persistent accessible label.
public struct LoopNameField: View {
  @Environment(\.loopColors) private var colors
  @FocusState private var focused: Bool
  @ScaledMetric private var scale: CGFloat = 1
  @Binding private var value: String
  private let label: String
  private let placeholder: String
  private let focusRequest: Bool
  private let onFocusChanged: (Bool) -> Void

  public init(
    _ label: String, value: Binding<String>, placeholder: String = "", focusRequest: Bool = false,
    onFocusChanged: @escaping (Bool) -> Void = { _ in }
  ) {
    self.label = label
    self._value = value
    self.placeholder = placeholder
    self.focusRequest = focusRequest
    self.onFocusChanged = onFocusChanged
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: .zero) {
      Text(label).loopText(LoopControlType.label).foregroundStyle(colors.muted).accessibilityHidden(true)
      TextField("", text: $value, prompt: Text(placeholder).foregroundColor(colors.muted)).textFieldStyle(.plain)
        .appTextStyle(LoopType.scaled(LoopControlType.field, by: scale))
        .foregroundStyle(colors.onBackground).tint(colors.action).accessibilityLabel(label)
        .focused($focused).frame(minHeight: 48)
      Rectangle().fill(colors.onBackground.opacity(colors.highContrast ? 1 : 0.15)).frame(height: AppLayout.hairline)
    }
    .onChange(of: focused) { _, value in onFocusChanged(value) }
    .task(id: focusRequest) { focused = focusRequest }
  }
}

/// The label stays visible when composing or editing an existing list.
public struct LoopDescriptionField: View {
  @Environment(\.loopColors) private var colors
  @Environment(\.colorSchemeContrast) private var contrast
  @FocusState private var focused: Bool
  @ScaledMetric private var scale: CGFloat = 1
  @Binding private var value: String
  private let label: String
  private let placeholder: String

  public init(_ label: String, value: Binding<String>, placeholder: String = "") {
    self.label = label
    self._value = value
    self.placeholder = placeholder
  }

  public var body: some View {
    let shape = RoundedRectangle(cornerRadius: 18)
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      Text(label).loopText(LoopControlType.label).foregroundStyle(colors.muted).accessibilityHidden(true)
      TextField("", text: $value, prompt: Text(placeholder).foregroundColor(colors.muted), axis: .vertical)
        .textFieldStyle(.plain)
        .appTextStyle(LoopType.scaled(LoopControlType.description, by: scale))
        .foregroundStyle(colors.onBackground).tint(colors.action).accessibilityLabel(label)
        .focused($focused)
        .padding(15).frame(minHeight: 76, alignment: .topLeading)
        .background(colors.soft, in: shape)
        .overlay {
          if focused || colors.highContrast || contrast == .increased {
            shape.strokeBorder(focused ? colors.edge : colors.muted, lineWidth: 1.5)
              .allowsHitTesting(false)
          }
        }
        .contentShape(shape).onTapGesture { focused = true }
    }
  }
}
