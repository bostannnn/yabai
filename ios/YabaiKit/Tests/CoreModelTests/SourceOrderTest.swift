import Testing
@testable import CoreModel

struct SourceOrderTest {
  @Test("a non-default rail order wins over the input order")
  func nonDefaultOrder() {
    let order: [SourceType] = [.LOCAL, .GRIMMORY, .STUMP, .KAVITA]
    #expect(SourceType.allCases.inRailOrder(order) == order)
  }
  @Test("sources missing from a saved order are appended in declaration order")
  func missingSources() {
    #expect(SourceType.allCases.reversed().inRailOrder([.GRIMMORY]) == [.GRIMMORY, .KAVITA, .STUMP, .LOCAL])
    #expect(SourceType.allCases.reversed().inRailOrder([]) == SourceType.allCases)
  }
  @Test("a subset stays a subset without duplicates or mutations")
  func subset() {
    let sources: [SourceType] = [.GRIMMORY, .KAVITA, .GRIMMORY]
    let order: [SourceType] = [.LOCAL, .KAVITA, .KAVITA]
    #expect(sources.inRailOrder(order) == [.KAVITA, .GRIMMORY])
    #expect(sources == [.GRIMMORY, .KAVITA, .GRIMMORY])
    #expect(order == [.LOCAL, .KAVITA, .KAVITA])
    #expect([SourceType]().inRailOrder(order) == [])
  }
}

extension SourceOrderTest {
  @Test("Swift Sequence input can be consumed only once")
  func singlePassSequence() {
    let iterator = AnyIterator([SourceType.STUMP, .KAVITA, .STUMP, .LOCAL].makeIterator())
    let sequence = AnySequence { iterator }
    #expect(sequence.inRailOrder([.LOCAL]) == [.LOCAL, .KAVITA, .STUMP])
    #expect(iterator.next() == nil)
  }
}
