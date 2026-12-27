import SwiftUI

/// A single-line editable title with a persistent accessible label.
public struct LoopNameField<Trailing: View>: View {
  @Environment(\.loopColors) private var colors
  @FocusState private var focused: Bool
  @Binding private var value: String
  private let label: String
  private let placeholder: String
  private let enabled, secure, readingTitle: Bool
  private let contentType: AppTextContentType?
  private let onSubmit: () -> Void
  private let trailing: Trailing
  private let focusRequest: Bool
  private let onFocusChanged: (Bool) -> Void

  public init(
    _ label: String, value: Binding<String>, readingTitle: Bool = false, placeholder: String = "", focusRequest: Bool = false,
    onFocusChanged: @escaping (Bool) -> Void = { _ in }, enabled: Bool = true, secure: Bool = false,
    contentType: AppTextContentType? = nil, onSubmit: @escaping () -> Void = {},
    @ViewBuilder trailing: () -> Trailing = { EmptyView() }
  ) {
    self.readingTitle = readingTitle
    self.enabled = enabled
    self.secure = secure
    self.contentType = contentType
    self.onSubmit = onSubmit
    self.trailing = trailing()
    self.label = label
    self._value = value
    self.placeholder = placeholder
    self.focusRequest = focusRequest
    self.onFocusChanged = onFocusChanged
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: .zero) {
      Text(label).loopText(LoopControlType.label).foregroundStyle(colors.muted).accessibilityHidden(true)
      HStack(spacing: AppLayout.headingGap) {
        let prompt = Text(placeholder).foregroundColor(colors.muted)
        Group {
          if secure { SecureField("", text: $value, prompt: prompt) }
          else { TextField("", text: $value, prompt: prompt) }
        }.textFieldStyle(.plain)
        .onSubmit(onSubmit)
        #if os(iOS)
        .keyboardType(contentType == .URL ? .URL : .default)
        .modifier(AppFieldAutofill(contentType: contentType))
        #endif
        .loopText(readingTitle ? LoopType.title.adjusted(size: 28, lineHeight: 34) : LoopControlType.field)
        .foregroundStyle(colors.onBackground).tint(colors.action).accessibilityLabel(label)
        .focused($focused).frame(minHeight: readingTitle ? NumberFieldDefaults.height : 48)
        trailing
      }
      Rectangle().fill(focused ? colors.action : colors.hair).frame(height: AppLayout.hairline)
    }
    .disabled(!enabled)
    .onChange(of: focused) { _, value in onFocusChanged(value) }
    .task(latest: focusRequest) { focused = focusRequest }
  }
}

/// The label stays visible when composing or editing an existing list.
public struct LoopDescriptionField: View {
  @Environment(\.loopColors) private var colors
  @Environment(\.colorSchemeContrast) private var contrast
  @FocusState private var focused: Bool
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
        .loopText(LoopControlType.description)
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

private enum NumberFieldDefaults {
    static let number = LoopControlType.style(31, 740, -1.6).adjusted(lineHeight: 39)
    static let height: CGFloat = 52
}

/// One editable bound. The caller decides which digits and ranges are valid.
public struct LoopNumberField: View {
    private let readOnly: Bool
    @Environment(\.loopColors) private var colors
    @FocusState private var focused: Bool
    @Binding private var value: String
    private let label, placeholder: String
    private let onDone: () -> Void
    private let onFocusChanged: (Bool) -> Void

    public init(_ label: String, value: Binding<String>, placeholder: String = "Any", readOnly: Bool = false,
                onFocusChanged: @escaping (Bool) -> Void = { _ in }, onDone: @escaping () -> Void = {}) {
        self.label = label
        self._value = value
        self.placeholder = placeholder
        self.readOnly = readOnly
        self.onDone = onDone
        self.onFocusChanged = onFocusChanged
    }

    private func finish() {
        focused = false
        onDone()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            Text(label).loopText(LoopControlType.label).foregroundStyle(colors.muted).accessibilityHidden(true)
            Group {
                if !readOnly {
                    TextField("", text: $value, prompt: Text(placeholder).foregroundColor(colors.muted))
                        .textFieldStyle(.plain)
                        .focused($focused)
                        .onChange(of: focused) { _, value in onFocusChanged(value) }
                        .submitLabel(.done).onSubmit(finish)
                        #if os(iOS)
                        .keyboardType(.numberPad)
                        .toolbar {
                            if focused {
                                ToolbarItemGroup(placement: .keyboard) {
                                    Spacer()
                                    Button("Done", action: finish)
                                }
                            }
                        }
                        #endif
                } else {
                    Text(value.isEmpty ? placeholder : value)
                        .foregroundStyle(value.isEmpty ? colors.muted : colors.onBackground)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
                .loopText(NumberFieldDefaults.number, relativeTo: .title)
                .monospacedDigit().foregroundStyle(colors.onBackground).tint(colors.action)
                .frame(minHeight: NumberFieldDefaults.height)
                .contentShape(Rectangle()).onTapGesture { if !readOnly { focused = true } }
                .accessibilityLabel(label)
            Rectangle().fill(focused ? colors.action : colors.hair).frame(height: AppLayout.hairline)
        }
    }
}
