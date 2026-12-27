import SwiftUI

// SwiftUI gives up on `onChange` and `.task(id:)` for the rest of a frame when their value changes several times in it
// ("tried to update multiple times per frame"), and it never comes back to the last value: a quick burst lost it in one
// round out of four. A page fed that way then stays as it was for good. These two are the same calls with a second look.

/// Knows the value a view last drew and the one its action last got.
@MainActor final class LatestValue<Value: Equatable> {
  private var latest: Value?
  private var delivered: Value?
  private var perform: ((Value, Value) -> Void)?
  private var looking = false

  func expect(_ value: Value, initial: Bool, perform: @escaping (Value, Value) -> Void) {
    self.perform = perform
    if latest == nil, !initial { delivered = .some(value) }
    latest = .some(value)
    guard !looking, delivered != latest else { return }
    looking = true
    // SwiftUI's own call comes within this update, so by then only a value it dropped is still missing.
    DispatchQueue.main.async {
      MainActor.assumeIsolated {
        self.looking = false
        if let latest = self.latest { self.deliver(latest) }
      }
    }
  }

  func deliver(_ value: Value) {
    guard delivered != .some(value) else { return }
    let old = delivered ?? value
    delivered = .some(value)
    perform?(old, value)
  }
}

private struct OnLatest<Value: Equatable>: ViewModifier {
  let value: Value
  let initial: Bool
  let action: (Value, Value) -> Void
  @State private var last = LatestValue<Value>()

  func body(content: Content) -> some View {
    let _ = last.expect(value, initial: initial, perform: action)
    content.onChange(of: value, initial: initial) { _, new in last.deliver(new) }
  }
}

/// The running work of one view, for the value it was started with.
@MainActor final class LatestWork<Value: Equatable> {
  private var task: Task<Void, Never>?
  private var shown = false

  func appear(_ work: @escaping @MainActor () async -> Void) {
    shown = true
    start(work)
  }
  func start(_ work: @escaping @MainActor () async -> Void) {
    guard shown else { return }
    task?.cancel()
    // At once, as `.task(id:)` does: what needs no waiting, a cover in memory say, is there in the same frame.
    task = Task.immediate(priority: .userInitiated) { await work() }
  }
  func disappear() {
    shown = false
    task?.cancel()
    task = nil
  }
}

private struct TaskLatest<Value: Equatable>: ViewModifier {
  let value: Value
  let action: @MainActor () async -> Void
  @State private var work = LatestWork<Value>()

  func body(content: Content) -> some View {
    content
      .onAppear { work.appear(action) }
      .onDisappear { work.disappear() }
      .onLatest(of: value) { _, _ in work.start(action) }
  }
}

extension View {
  /// `onChange(of:)` that always gets the last value. Use it for anything the app changes by itself: a sync, a
  /// download, the server's answers.
  public func onLatest<Value: Equatable>(
    of value: Value, initial: Bool = false, _ action: @escaping (_ old: Value, _ new: Value) -> Void
  ) -> some View {
    modifier(OnLatest(value: value, initial: initial, action: action))
  }

  public func onLatest<Value: Equatable>(
    of value: Value, initial: Bool = false, _ action: @escaping () -> Void
  ) -> some View {
    onLatest(of: value, initial: initial) { _, _ in action() }
  }

  /// `.task(id:)` that always ends up working on the last value.
  public func task<Value: Equatable>(
    latest value: Value, _ action: @escaping @MainActor () async -> Void
  ) -> some View {
    modifier(TaskLatest(value: value, action: action))
  }
}
