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
        .appTextStyle(LoopType.scaled(LoopType.title.adjusted(size: 28, lineHeight: 34), by: scale))
        .foregroundStyle(colors.onBackground).tint(colors.action).accessibilityLabel(label)
        .focused($focused).frame(minHeight: 52)
      Rectangle().fill(focused ? colors.action : colors.hair).frame(height: AppLayout.hairline)
    }
    .onChange(of: focused) { _, value in onFocusChanged(value) }
    .task(id: focusRequest) { focused = focusRequest }
  }
}
