import SwiftUI

extension View {
  public func detectReaderZoomGestures(_ machine: ReaderZoomGestureMachine) -> some View {
    modifier(ReaderTouchSource(onSamples: { machine.receive($0) }, onCancel: { machine.cancel() }))
  }
  public func pageCurlDragGesture(
    _ machine: PageCurlDragGestureMachine, controller: PageCurlDragController,
    key: String = "default"
  ) -> some View {
    modifier(ReaderTouchSource(onSamples: { machine.receive($0) }, onCancel: { machine.cancel() }))
      .onChange(of: key) { _, _ in
        machine.cancel()
        controller.dispose()
      }
      .onChange(of: machine.enabled) { _, _ in
        machine.cancel()
        controller.dispose()
      }
      .onChange(of: machine.rightToLeft) { _, _ in
        machine.cancel()
        controller.dispose()
      }
      .onDisappear {
        machine.cancel()
        controller.dispose()
      }
  }
}
/// Native touch input attached by SwiftUI to this content's gesture region. Attaching a recognizer
/// to a UIViewRepresentable background's superview would also observe sibling chrome controls.
public struct ReaderTouchSource: ViewModifier {
  let onSamples: @MainActor ([ReaderPointerSample]) -> Bool
  let onCancel: @MainActor () -> Void
  public init(
    onSamples: @escaping @MainActor ([ReaderPointerSample]) -> Bool,
    onCancel: @escaping @MainActor () -> Void
  ) {
    self.onSamples = onSamples
    self.onCancel = onCancel
  }
  public func body(content: Content) -> some View {
    #if os(iOS)
      content.gesture(ReaderTouchRepresentable(onSamples: onSamples, onCancel: onCancel))
        .onDisappear { onCancel() }
    #else
      content
    #endif
  }
}
#if os(iOS)
  import UIKit
  private enum ReaderTouchDefaults {
    static let systemEdgeWidth: CGFloat = 20
    static let slop: CGFloat = 8
  }
  private struct ReaderTouchRepresentable: UIGestureRecognizerRepresentable {
    let onSamples: @MainActor ([ReaderPointerSample]) -> Bool
    let onCancel: @MainActor () -> Void
    func makeUIGestureRecognizer(context: Context) -> ReaderPointerRecognizer {
      let recognizer = ReaderPointerRecognizer(target: nil, action: nil)
      updateUIGestureRecognizer(recognizer, context: context)
      return recognizer
    }
    func updateUIGestureRecognizer(_ recognizer: ReaderPointerRecognizer, context: Context) {
      recognizer.onSamples = onSamples
      recognizer.onCancel = onCancel
      let converter = context.converter
      recognizer.localPoint = { converter.convert(globalPoint: $0.location(in: nil), to: .local) }
    }
  }
  private final class ReaderPointerRecognizer: UIGestureRecognizer, UIGestureRecognizerDelegate {
    var localPoint: (UITouch) -> CGPoint = { $0.location(in: nil) }
    var onSamples: @MainActor ([ReaderPointerSample]) -> Bool = { _ in false }
    var onCancel: @MainActor () -> Void = {}
    private var pointers: [(UITouch, Int)] = []
    private var nextID = 0
    private var edgeStart: CGPoint?
    override init(target: Any?, action: Selector?) {
      super.init(target: target, action: action)
      delegate = self
      cancelsTouchesInView = true
      delaysTouchesBegan = false
      delaysTouchesEnded = false
    }
    required init?(coder: NSCoder) { return nil }
    func gestureRecognizer(
      _ gestureRecognizer: UIGestureRecognizer,
      shouldRequireFailureOf otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
      otherGestureRecognizer is UIScreenEdgePanGestureRecognizer
    }
    func gestureRecognizer(
      _ gestureRecognizer: UIGestureRecognizer,
      shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
      // Observe taps/selection without claiming them. Active transforms consume the touch stream.
      state == .possible
    }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
      for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
        if pointers.isEmpty {
          let point = touch.location(in: touch.window)
          if point.x <= ReaderTouchDefaults.systemEdgeWidth { edgeStart = point }
        }
        pointers.append((touch, nextID))
        nextID += 1
      }
      send(event)
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
      if let edgeStart, let first = pointers.first {
        let current = first.0.location(in: first.0.window)
        if hypot(current.x - edgeStart.x, current.y - edgeStart.y) > ReaderTouchDefaults.slop {
          onCancel()
          state = .failed
          return
        }
      }
      send(event)
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
      send(event)
      pointers.removeAll { touches.contains($0.0) }
      if pointers.isEmpty { state = state == .began || state == .changed ? .ended : .failed }
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
      onCancel()
      state = .cancelled
    }
    override func reset() {
      super.reset()
      if !pointers.isEmpty { onCancel() }
      pointers = []
      edgeStart = nil
    }
    private func send(_ event: UIEvent) {
      let samples = pointers.map { touch, id in
        ReaderPointerSample(
          id: id, position: ReaderOffset(localPoint(touch)),
          pressed: touch.phase != .ended && touch.phase != .cancelled,
          timeMillis: Int64(touch.timestamp * 1000))
      }
      let consumed = onSamples(samples)
      if consumed && edgeStart == nil { state = state == .possible ? .began : .changed }
    }
  }
#endif
