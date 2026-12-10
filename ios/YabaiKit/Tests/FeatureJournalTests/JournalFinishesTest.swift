import Foundation
import Testing

@testable import FeatureJournal

struct JournalFinishesTest {
  let oct = jDate(10, 10, 12), sep = jDate(9, 10, 12)
  @Test("turning back from the end on the same visit takes the finish back") func test0() throws {
    let finish = jEvent("visit-finish", type: .FINISHED, from: 0.3, to: 1, at: oct + 2_000)
    let event = try #require(
      takeBackVisitFinish(
        input: jInput(percent: 0.3, at: oct + 3_000, visit: oct + 1_000), latestEvent: finish,
        hasEarlierEvents: true))
    #expect(event.id == "visit-finish")
    #expect(event.eventType == .CONTINUED)
    #expect(event.toPercent == 0.3)
  }
  @Test("a finish that was the book's only event goes back to started") func test1() throws {
    let finish = jEvent(type: .FINISHED, to: 1, at: oct + 2_000)
    #expect(
      takeBackVisitFinish(
        input: jInput(percent: 0.1, at: oct + 3_000, visit: oct + 1_000), latestEvent: finish,
        hasEarlierEvents: false)?.eventType == .STARTED)
  }
  @Test("a finish from an earlier visit stays when the place goes back") func test2() throws {
    let finish = jEvent(type: .FINISHED, from: 0.3, to: 1, at: sep)
    #expect(
      takeBackVisitFinish(
        input: jInput(percent: 0.3, at: oct + 3_000, visit: oct), latestEvent: finish,
        hasEarlierEvents: true) == nil)
  }
  @Test("a finish stays when the place only moves within the last pages") func test3() throws {
    let finish = jEvent(type: .FINISHED, from: 0.3, to: 1, page: 100, at: oct + 2_000)
    #expect(
      takeBackVisitFinish(
        input: jInput(page: 99, percent: 0.99, at: oct + 3_000, visit: oct + 1_000),
        latestEvent: finish, hasEarlierEvents: true) == nil)
  }
  @Test("a finish from the server stays") func test4() throws {
    var finish = jEvent(type: .FINISHED, from: 0.3, to: 1, at: oct + 2_000)
    finish.remoteEventId = "session-1"
    #expect(
      takeBackVisitFinish(
        input: jInput(percent: 0.3, at: oct + 3_000, visit: oct + 1_000), latestEvent: finish,
        hasEarlierEvents: true) == nil)
  }
  @Test("a finished book started over is read again") func test5() throws {
    let finish = jEvent(type: .FINISHED, from: 0.3, to: 1, page: 100, at: sep)
    let event = try #require(
      buildJournalEvent(
        input: jInput(page: 2, percent: 0.02, at: oct), latestEvent: finish,
        timeZone: journalTestZone))
    #expect(event.eventType == .STARTED)
    #expect(event.fromPercent == 0.02)
  }
  @Test("a finished book's last chapters read again are progress") func test6() throws {
    let finish = jEvent(type: .FINISHED, from: 0.3, to: 1, page: 100, at: sep)
    #expect(
      buildJournalEvent(
        input: jInput(page: 85, percent: 0.85, at: oct), latestEvent: finish,
        timeZone: journalTestZone)?.eventType == .CONTINUED)
  }
  @Test("a finished book opened at its end records nothing") func test7() throws {
    let finish = jEvent(type: .FINISHED, from: 0.3, to: 1, page: 100, at: sep)
    #expect(
      buildJournalEvent(
        input: jInput(page: 99, percent: 0.99, at: oct), latestEvent: finish,
        timeZone: journalTestZone) == nil)
  }
  @Test("a look at a finished book does not finish it again") func test8() throws {
    let events = [
      jEvent("read", type: .FINISHED, from: 0, to: 1, at: sep),
      jEvent("look", type: .FINISHED, from: 1, to: 1, at: oct),
    ].withFinishesOncePerRead()
    #expect(events.map(\.eventType) == [.FINISHED, .CONTINUED])
  }
  @Test("the last chapters read again do not finish the book again") func test9() throws {
    let events = [
      jEvent("read", type: .FINISHED, from: 0, to: 1, at: sep),
      jEvent("back", type: .CONTINUED, from: 1, to: 0.85, at: oct),
      jEvent("again", type: .FINISHED, from: 0.85, to: 1, at: oct + 1_000),
    ].withFinishesOncePerRead()
    #expect(try jSingle(events, matching: { $0.id == "again" }).eventType == .CONTINUED)
  }
  @Test("a book started over and finished is finished twice") func test10() throws {
    let pieces = [
      jEvent("read", type: .FINISHED, from: 0, to: 1, at: sep),
      jEvent("start-over", type: .STARTED, from: 0.02, to: 0.4, at: oct),
      jEvent("again", type: .FINISHED, from: 0.4, to: 1, at: oct + 1_000),
    ].withFinishesOncePerRead()
    let oneGo = [
      jEvent("read", type: .FINISHED, from: 0, to: 1, at: sep),
      jEvent("again", type: .FINISHED, from: 0, to: 1, at: oct),
    ].withFinishesOncePerRead()
    #expect(try jSingle(pieces, matching: { $0.id == "again" }).eventType == .FINISHED)
    #expect(try jSingle(oneGo, matching: { $0.id == "again" }).eventType == .FINISHED)
  }
  @Test("a book read twice is finished in each month it was finished in") func test11() throws {
    let snapshot = JournalStateComputer(nowEpochMillis: { jDate(10, 10, 12) }).snapshot(
      events: [
        jEvent("read", type: .FINISHED, from: 0, to: 1, at: sep),
        jEvent("start-over", type: .STARTED, from: 0.01, to: 0.5, at: oct),
        jEvent("again", type: .FINISHED, from: 0.5, to: 1, at: oct + 1_000),
      ], entries: [], timeZone: journalTestZone)
    for date in [sep, oct] {
      let period = computePeriodOverview(
        snapshot: snapshot, period: .MONTH, referenceEpochMillis: date, timeZone: journalTestZone)
      #expect(period.finishedItems.map { $0.item.itemId } == [testBook.id])
      #expect(period.stats.booksFinished == 1)
    }
  }
  @Test("a book only looked at again stays finished in its month alone") func test12() throws {
    let snapshot = JournalStateComputer(nowEpochMillis: { jDate(10, 10, 12) }).snapshot(
      events: [
        jEvent("read", type: .FINISHED, from: 0, to: 1, at: sep),
        jEvent("look", type: .FINISHED, from: 1, to: 1, at: oct),
      ], entries: [], timeZone: journalTestZone)
    let september = computePeriodOverview(
      snapshot: snapshot, period: .MONTH, referenceEpochMillis: sep, timeZone: journalTestZone)
    let october = computePeriodOverview(
      snapshot: snapshot, period: .MONTH, referenceEpochMillis: oct, timeZone: journalTestZone)
    #expect(september.finishedItems.map { $0.item.itemId } == [testBook.id])
    #expect(october.finishedItems.isEmpty)
    #expect(october.stats.booksFinished == 0)
    #expect(snapshot.monthStats.booksFinished == 0)
  }
}
