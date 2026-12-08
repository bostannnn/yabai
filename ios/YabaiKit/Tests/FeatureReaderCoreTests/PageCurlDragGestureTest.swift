import Testing

@testable import FeatureReaderCore

@MainActor struct PageCurlDragGestureTest {
  @Test("Added: curl slop target and release velocity") func drag() {
    var request: PageCurlDragRequest?
    let machine = PageCurlDragGestureMachine(onRequest: { request = $0 })
    #expect(!machine.receive([pointer(200)]))
    #expect(!machine.receive([pointer(192, time: 10)]))
    #expect(machine.receive([pointer(180, time: 20)]))
    #expect(request?.target == .Next)
    #expect(request?.start == .init(x: 192, y: 0))
    machine.receive([pointer(150, pressed: false, time: 50)])
    #expect(request?.sample.value.released == true)
    expectNear(request?.sample.value.horizontalVelocity ?? 0, -1014.2857)
  }
  @Test("Added: curl yields vertical long-press selection and multiple pointers") func yields() {
    for kind in 0..<4 {
      var requests = 0
      var cancels = 0
      let machine = PageCurlDragGestureMachine(
        yieldToLongPress: true, isSelectingText: { kind == 2 }, onRequest: { _ in requests += 1 },
        onCancelRequest: { cancels += 1 })
      machine.receive([pointer(200)])
      switch kind {
      case 0: machine.receive([pointer(195, 40, time: 20)])
      case 1: machine.receive([pointer(195, time: 501)])
      case 2: machine.receive([pointer(150, time: 20)])
      default: machine.receive([pointer(150, time: 20), pointer(300, id: 2, time: 20)])
      }
      #expect(machine.yielded)
      #expect(requests == 0)
      if kind == 3 { #expect(cancels == 0) }
    }
  }
  @Test("Added: busy curls retain a new swipe and consumed cancellation cannot flick") func busy() {
    var request: PageCurlDragRequest?
    var cancels = 0
    let machine = PageCurlDragGestureMachine(
      isBusy: { true }, canStartTurn: { _ in false }, onRequest: { request = $0 },
      onCancelRequest: { cancels += 1 })
    #expect(machine.receive([pointer(200)]))
    machine.receive([pointer(100, time: 20)])
    #expect(request != nil)
    machine.receive([pointer(50, pressed: false, time: 25, consumed: true)])
    #expect(cancels > 0)
    #expect(request?.sample.value.released == false)
  }
}
