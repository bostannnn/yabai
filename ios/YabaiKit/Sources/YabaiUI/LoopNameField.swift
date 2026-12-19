import SwiftUI

/// A single-line editable title with a persistent accessible label.
public struct LoopNameField: View {
  @Environment(\.loopColors) private var colors
  @FocusState private var focused: Bool
  @ScaledMetric private var scale: CGFloat = 1
  @Binding private var value: String
  private let label: String
  private let focusRequest: Bool
  private let onFocusChanged: (Bool) -> Void

  public init(
    _ label: String, value: Binding<String>, focusRequest: Bool = false,
    onFocusChanged: @escaping (Bool) -> Void = { _ in }
  ) {
    self.label = label
    self._value = value
    self.focusRequest = focusRequest
    self.onFocusChanged = onFocusChanged
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: .zero) {
      Text(label).loopText(LoopType.caption).foregroundStyle(colors.muted).accessibilityHidden(true)
      TextField("", text: $value).textFieldStyle(.plain)
        .appTextStyle(LoopType.scaled(LoopType.body.adjusted(size: 18, lineHeight: 24), by: scale))
        .foregroundStyle(colors.onBackground).tint(colors.action).accessibilityLabel(label)
        .focused($focused).frame(minHeight: 52)
      Rectangle().fill(focused ? colors.action : colors.hair).frame(height: AppLayout.hairline)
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
    let shape = RoundedRectangle(cornerRadius: 16)
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      Text(label).loopText(LoopType.caption).foregroundStyle(colors.muted).accessibilityHidden(true)
      TextField("", text: $value, prompt: Text(placeholder).foregroundColor(colors.muted), axis: .vertical)
        .textFieldStyle(.plain)
        .appTextStyle(LoopType.scaled(LoopType.body, by: scale))
        .foregroundStyle(colors.onBackground).tint(colors.action).accessibilityLabel(label)
        .focused($focused)
        .padding(16).frame(minHeight: 76, alignment: .topLeading)
        .background(colors.raised, in: shape)
        .overlay {
          if focused || colors.highContrast || contrast == .increased {
            shape.strokeBorder(focused ? colors.action : colors.muted, lineWidth: AppLayout.hairline)
              .allowsHitTesting(false)
          }
        }
        .contentShape(shape).onTapGesture { focused = true }
    }
  }
}
