import Testing

@testable import FeatureReaderCore

func pointer(
  _ x: Float, _ y: Float = 0, id: Int = 1, pressed: Bool = true, time: Int64 = 0,
  consumed: Bool = false
) -> ReaderPointerSample {
  .init(id: id, position: .init(x: x, y: y), pressed: pressed, timeMillis: time, consumed: consumed)
}
@MainActor struct ReaderZoomGesturesTest {
  @Test("Added: undecided pan callbacks include exact remainder and single finger end") func pan() {
    var events: [String] = []
    var available = ReaderOffset.zero
    var ended: ReaderPanAxis?
    let machine = ReaderZoomGestureMachine(
      viewportCenter: { .zero }, canPan: { _ in true },
      onPointerDown: { events.append("down") }, onTransformStart: { events.append("start") },
      onPan: { delta in
        events.append("pan")
        return delta * 0.25
      },
      onPanRemainder: { _, _, rest in
        events.append("remainder")
        available = rest
      },
      onTransform: { _, _, _ in events.append("transform") },
      onTransformEnd: { _, axis in
        events.append("end")
        ended = axis
      })
    #expect(!machine.receive([pointer(0)]))
    #expect(!machine.receive([pointer(8, time: 10)]))
    #expect(machine.mode == .Undecided)
    #expect(machine.receive([pointer(20, time: 20)]))
    #expect(machine.mode == .Pan)
    expectOffset(available, .init(x: 9, y: 0))
    machine.receive([pointer(20, pressed: false, time: 30)])
    #expect(events == ["down", "start", "pan", "remainder", "end"])
    #expect(ended == .Horizontal)
  }
  @Test("Added: yielded gestures never reclaim later movement or end") func yielded() {
    var callbacks = 0
    let machine = ReaderZoomGestureMachine(
      viewportCenter: { .zero }, canPan: { _ in false }, onPointerDown: {},
      onTransformStart: { callbacks += 1 }, onPan: { $0 },
      onTransform: { _, _, _ in callbacks += 1 }, onTransformEnd: { _, _ in callbacks += 1 })
    machine.receive([pointer(0)])
    machine.receive([pointer(12)])
    #expect(machine.mode == .Yielded)
    machine.receive([pointer(100), pointer(200, id: 2)])
    machine.receive([pointer(100, pressed: false), pointer(200, id: 2, pressed: false)])
    #expect(callbacks == 0)
  }
  @Test("Added: pinch transform and a two-finger finish omit end") func transform() {
    var starts = 0
    var ends = 0
    var zoom: Float = 0
    let machine = ReaderZoomGestureMachine(
      viewportCenter: { .zero }, canPan: { _ in false }, onPointerDown: {},
      onTransformStart: { starts += 1 }, onPan: { $0 }, onTransform: { _, _, z in zoom = z },
      onTransformEnd: { _, _ in ends += 1 })
    machine.receive([pointer(0)])
    machine.receive([pointer(0), pointer(100, id: 2)])
    machine.receive([pointer(-20), pointer(120, id: 2)])
    #expect(machine.mode == .Transform)
    #expect(starts == 1)
    expectNear(zoom, 1.4)
    machine.receive([pointer(-20, pressed: false), pointer(120, id: 2, pressed: false)])
    #expect(ends == 0)
  }
  @Test(
    "Added: pointer-count changes reset accumulators and pan promotes to transform without another start"
  ) func handoff() {
    var starts = 0
    var endAxis: ReaderPanAxis? = .Vertical
    let machine = ReaderZoomGestureMachine(
      viewportCenter: { .zero }, canPan: { _ in true }, onPointerDown: {},
      onTransformStart: { starts += 1 }, onPan: { $0 }, onTransform: { _, _, _ in },
      onTransformEnd: { _, axis in endAxis = axis })
    machine.receive([pointer(0)])
    machine.receive([pointer(7)])
    machine.receive([pointer(7), pointer(100, id: 2)])
    machine.receive([pointer(9), pointer(102, id: 2)])
    #expect(machine.mode == .Undecided)
    machine.receive([pointer(9), pointer(102, id: 2, pressed: false)])
    machine.receive([pointer(19)])
    #expect(machine.mode == .Pan)
    machine.receive([pointer(19), pointer(102, id: 2)])
    #expect(machine.mode == .Transform && starts == 1)
    machine.receive([pointer(19), pointer(102, id: 2, pressed: false)])
    machine.receive([pointer(19, pressed: false)])
    #expect(endAxis == nil)
  }
  @Test("Added: velocity uses 100 ms window zeroes below 50 and caps at 8000") func velocity() {
    var tracker = ReaderPointerVelocity()
    tracker.add(pointer(-900, time: 0))
    tracker.add(pointer(0, time: 101))
    tracker.add(pointer(0.4, time: 111))
    expectOffset(tracker.velocity(minimum: 50), .zero)
    tracker.reset()
    tracker.add(pointer(0, time: 0))
    tracker.add(pointer(100, time: 10))
    expectOffset(tracker.velocity(minimum: 50), .init(x: 8000, y: 0))
    tracker.reset()
    tracker.add(pointer(0, time: 0))
    tracker.add(pointer(5, time: 100))
    expectNear(tracker.velocity(minimum: 50).x, 50)
  }
}
