import CoreModel
import Testing

struct CoreModelCurrentValueFlowTest {
  @Test("CurrentValueFlow is available from CoreModel and replays its current value")
  func currentValue() async throws {
    let flow = CurrentValueFlow(1)
    flow.update { $0 += 1 }
    #expect(flow.value == 2)
    var iterator = flow.makeAsyncIterator()
    #expect(try await iterator.next() == 2)
  }
  @Test("CurrentValueFlow conflates updates to the latest distinct value")
  func conflation() async throws {
    let flow = CurrentValueFlow(0)
    var iterator = flow.makeAsyncIterator()
    #expect(try await iterator.next() == 0)
    flow.set(1)
    flow.set(1)
    flow.set(2)
    #expect(try await iterator.next() == 2)
  }
}
