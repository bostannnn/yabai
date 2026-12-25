import SwiftUI
import YabaiUI

@MainActor public struct SettingsTagsPage {
  public let summary: String
  let content: () -> AnyView

  public init<Content: View>(summary: String, @ViewBuilder content: @escaping () -> Content) {
    self.summary = summary
    self.content = { AnyView(content()) }
  }
}

enum SettingsTransition {
  case forward, backward, fadeThrough

  static func between(_ from: SettingsPage?, _ to: SettingsPage?) -> Self {
    if from == nil || to?.parent == from { return .forward }
    if to == nil || from?.parent == to { return .backward }
    return .fadeThrough
  }
}

/// One native push for a page and a second one for what it opens: a notice, or a server's own pages.
/// The host owns the page key.
@MainActor struct SettingsRoute {
  let page: SettingsPage?
  let onPageChanged: (SettingsPage?) -> Void
  /// The app's page right now. A page that slides off is not refreshed any more, so `page` in its bindings is
  /// old: after the Settings tab has closed everything, it would still report "back to the server".
  let current: () -> SettingsPage?

  init(page: SettingsPage?, onPageChanged: @escaping (SettingsPage?) -> Void, current: (() -> SettingsPage?)? = nil) {
    self.page = page
    self.onPageChanged = onPageChanged
    self.current = current ?? { page }
  }

  var first: SettingsPage? { page?.parent ?? page }
  var child: SettingsPage? { page?.parent == nil ? nil : page }
  func open(_ target: SettingsPage) { onPageChanged(target) }
  func back() { if let page = current() { onPageChanged(page.parent) } }
  var presentsPage: Binding<Bool> {
    Binding(get: { page != nil }, set: { if !$0 && current() != nil { onPageChanged(nil) } })
  }
  var presentsChild: Binding<Bool> {
    Binding(get: { child != nil }, set: { if !$0 && current()?.parent != nil { back() } })
  }
}

/// Keep the outgoing content mounted while the stack performs a native pop. Only a
/// replacement at the same depth needs a local transition.
@MainActor @Observable final class SettingsDestinationOwner {
  private(set) var shown: SettingsPage?
  init(_ page: SettingsPage?) { shown = page }

  func receive(_ page: SettingsPage?, reduceMotion: Bool) {
    guard let page, page != shown else { return }
    switch SettingsTransition.between(shown, page) {
    case .forward, .backward: shown = page
    case .fadeThrough:
      withAnimation(reduceMotion ? nil : AppMotion.effects) { shown = page }
    }
  }
}

struct SettingsDestination<Content: View>: View {
  let page: SettingsPage?
  let content: (SettingsPage) -> Content
  @State private var owner: SettingsDestinationOwner
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  init(page: SettingsPage?, @ViewBuilder content: @escaping (SettingsPage) -> Content) {
    self.page = page
    self.content = content
    _owner = State(initialValue: SettingsDestinationOwner(page))
  }

  var body: some View {
    ZStack {
      if let shown = owner.shown {
        content(shown).id(shown).transition(
          .asymmetric(
            insertion: .opacity.combined(with: .scale(scale: AppMotion.fadeThroughInitialScale))
              .animation(
                reduceMotion
                  ? nil : AppMotion.effects.delay(Double(AppMotion.screenFadeOutMillis) / 1000)),
            removal: .opacity))
      }
    }.onChange(of: page) { _, value in owner.receive(value, reduceMotion: reduceMotion) }
  }
}
