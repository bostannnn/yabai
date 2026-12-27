import SwiftUI
import YabaiUI

/// The text in a server field, a step ahead of the app. What you type reaches the app a turn later, so a field
/// bound straight to the app's value takes the older text back between two quick keys and loses letters.
@MainActor @Observable final class FieldDraft {
  private(set) var text: String
  /// Typed and handed on, not seen back from the app yet.
  @ObservationIgnored private var sent: [String] = []

  init(_ text: String) { self.text = text }

  func type(_ value: String, send: (String) -> Void) {
    guard value != text else { return }
    text = value
    sent.append(value)
    send(value)
  }

  /// The app's value coming back is no news. Any other one is: the saved server restored, a password used up.
  func receive(_ value: String) {
    if let echo = sent.lastIndex(of: value) {
      sent.removeSubrange(...echo)
    } else {
      sent = []
      text = value
    }
  }
}

/// Owns the draft of one field for as long as the field is on screen.
struct DraftedField<Content: View>: View {
  private let value: Binding<String>
  private let content: (Binding<String>) -> Content
  @State private var draft: FieldDraft

  init(_ value: Binding<String>, @ViewBuilder content: @escaping (Binding<String>) -> Content) {
    self.value = value
    self.content = content
    _draft = State(initialValue: FieldDraft(value.wrappedValue))
  }

  var body: some View {
    content(Binding(get: { draft.text }, set: { draft.type($0) { value.wrappedValue = $0 } }))
      .onLatest(of: value.wrappedValue) { _, new in draft.receive(new) }
  }
}
