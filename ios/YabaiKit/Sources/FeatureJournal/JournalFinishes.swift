import CoreModel

let JournalStartedOverPercent = 0.1
extension Array where Element == JournalReadingEvent {
  func withFinishesOncePerRead() -> Self {
    let groups = ModelStringMap(map { ($0.itemId, [$0]) }, uniquingKeysWith: +)
    var repeated = ModelStringSet()
    for events in groups.values {
      var finished = false
      var startedOver = false
      for event in events.sorted(by: { $0.occurredAtEpochMillis < $1.occurredAtEpochMillis }) {
        let fromStart = event.fromPercent.map { $0 < JournalStartedOverPercent } == true
        if event.eventType == .FINISHED {
          let counts = !finished || startedOver || fromStart
          finished = true
          startedOver = false
          if !counts { repeated.insert(event.id) }
        } else if fromStart || event.toPercent.map({ $0 < JournalStartedOverPercent }) == true {
          startedOver = true
        }
      }
    }
    return map { event in
      var result = event
      if repeated.contains(event.id) { result.eventType = .CONTINUED }
      return result
    }
  }
}
