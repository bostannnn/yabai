import CoreCommon
import CoreModel
import SwiftUI

@MainActor @Observable public final class ReaderSessionLifecycle {
  public var onStart: () -> Void
  public var onLeave: (ReaderLeave) -> Void
  public var onBack: () -> Void
  public private(set) var closed = false
  private var appeared = false
  private var backgrounded = false
  public init(
    onStart: @escaping () -> Void, onLeave: @escaping (ReaderLeave) -> Void,
    onBack: @escaping () -> Void
  ) {
    self.onStart = onStart
    self.onLeave = onLeave
    self.onBack = onBack
  }
  public func appear() {
    guard !appeared else { return }
    appeared = true
    closed = false
    backgrounded = false
    onStart()
  }
  public func close() {
    guard !closed else { return }
    closed = true
    onLeave(.Close)
    onBack()
  }
  public func background() {
    guard appeared, !backgrounded, !closed else { return }
    backgrounded = true
    onLeave(.Stop)
  }
  public func foreground() {
    guard appeared, backgrounded, !closed else { return }
    backgrounded = false
    onStart()
  }
  public func disappear() {
    guard appeared else { return }
    if !closed {
      closed = true
      onLeave(.Close)
    }
    onLeave(.Dispose)
    appeared = false
  }
}
public struct ReaderSessionLifecycleEffect<Content: View>: View {
  let lifecycle: ReaderSessionLifecycle
  let content: Content
  @Environment(\.scenePhase) private var scenePhase
  public init(lifecycle: ReaderSessionLifecycle, @ViewBuilder content: () -> Content) {
    self.lifecycle = lifecycle
    self.content = content()
  }
  public var body: some View {
    content.preference(
      key: ReaderSessionClosePreference.self, value: ReaderSessionCloseAction(lifecycle: lifecycle)
    )
    .onAppear { lifecycle.appear() }.onDisappear { lifecycle.disappear() }
    .onChange(of: scenePhase) { _, phase in
      if phase == .background { lifecycle.background() }
      if phase == .active { lifecycle.foreground() }
    }.accessibilityElement(children: .contain)
    .accessibilityAction(.escape) { lifecycle.close() }
  }
}
/// Store this returned tracker in the reader's @State, keyed by the item/recorder/scope lifetime.
@MainActor public func rememberReaderActiveSessionTracker(
  item: ReadableItem, recorder: (any JournalReadingSessionRecorder)?, scope: TaskScope
) -> ReaderActiveSessionTracker? {
  recorder.map { ReaderActiveSessionTracker(item: item, recorder: $0, scope: scope) }
}

struct ReaderSessionCloseAction: Equatable {
  let lifecycle: ReaderSessionLifecycle
  static func == (lhs: Self, rhs: Self) -> Bool { lhs.lifecycle === rhs.lifecycle }
}
struct ReaderSessionClosePreference: PreferenceKey {
  static let defaultValue: ReaderSessionCloseAction? = nil
  static func reduce(
    value: inout ReaderSessionCloseAction?, nextValue: () -> ReaderSessionCloseAction?
  ) {
    if let next = nextValue() { value = next }
  }
}
