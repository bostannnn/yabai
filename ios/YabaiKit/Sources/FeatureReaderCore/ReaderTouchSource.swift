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
  package enum Disposition { case observe, consume, yieldToBack }

  // Check every sample, including the release of a flick with no intervening move.
  // Local page positions cannot identify a screen edge in the landscape safe area.
  package func route(_ samples: [ReaderPointerSample], edge: ReaderLeftEdge?,
                     windowPoint: @autoclosure () -> ReaderOffset) -> Disposition {
    if let edge, edge.yieldsPageGesture(at: windowPoint()) {
      onCancel()
      return .yieldToBack
    }
    return onSamples(samples) && edge == nil ? .consume : .observe
  }

  public func body(content: Content) -> some View {
    #if os(iOS)
      content.gesture(ReaderTouchRepresentable(source: self))
        .onDisappear { onCancel() }
    #else
      content
    #endif
  }
}
#if os(iOS)
  import UIKit
  private struct ReaderTouchRepresentable: UIGestureRecognizerRepresentable {
    let source: ReaderTouchSource
    func makeUIGestureRecognizer(context: Context) -> ReaderPointerRecognizer {
      let recognizer = ReaderPointerRecognizer(source: source)
      updateUIGestureRecognizer(recognizer, context: context)
      return recognizer
    }
    func updateUIGestureRecognizer(_ recognizer: ReaderPointerRecognizer, context: Context) {
      recognizer.source = source
      let converter = context.converter
      recognizer.localPoint = { converter.convert(globalPoint: $0.location(in: nil), to: .local) }
    }
  }
  private final class ReaderPointerRecognizer: UIGestureRecognizer, UIGestureRecognizerDelegate {
    var localPoint: (UITouch) -> CGPoint = { $0.location(in: nil) }
    var source: ReaderTouchSource
    private var pointers: [(UITouch, Int)] = []
    private var nextID = 0
    private var edge: ReaderLeftEdge?
    init(source: ReaderTouchSource) {
      self.source = source
      super.init(target: nil, action: nil)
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
          edge = ReaderLeftEdge(start: ReaderOffset(touch.location(in: touch.window)))
        }
        pointers.append((touch, nextID))
        nextID += 1
      }
      send()
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
      send()
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
      send()
      guard state != .failed else { return }
      pointers.removeAll { touches.contains($0.0) }
      if pointers.isEmpty { state = state == .began || state == .changed ? .ended : .failed }
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
      source.onCancel()
      pointers.removeAll()
      state = .cancelled
    }
    override func reset() {
      super.reset()
      if !pointers.isEmpty { source.onCancel() }
      pointers = []
      edge = nil
    }
    private func send() {
      guard let first = pointers.first?.0 else { return }
      let samples = pointers.map { touch, id in
        ReaderPointerSample(
          id: id, position: ReaderOffset(localPoint(touch)),
          pressed: touch.phase != .ended && touch.phase != .cancelled,
          timeMillis: Int64(touch.timestamp * 1000))
      }
      switch source.route(samples, edge: edge, windowPoint: ReaderOffset(first.location(in: first.window))) {
      case .observe: break
      case .consume: state = state == .possible ? .began : .changed
      case .yieldToBack:
        pointers.removeAll()
        state = .failed
      }
    }
  }
#endif
