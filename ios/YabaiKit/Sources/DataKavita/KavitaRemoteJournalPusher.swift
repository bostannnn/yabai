import CoreModel
import CoreNetwork
// Port of KavitaRemoteJournalPusher.kt.
import Foundation

public protocol KavitaJournalSessionClient: Sendable {
  func pushDirtyJournalEntries(
    items: [ReadableItem], journalRepository: any JournalRepository, pushJournalEntries: Bool
  ) async throws -> [any Error]
}
public struct KavitaRemoteJournalPusher: Sendable {
  private let sessionClient: any KavitaJournalSessionClient
  private let journalRepository: any JournalRepository
  public init(
    sessionClient: any KavitaJournalSessionClient, journalRepository: any JournalRepository
  ) {
    self.sessionClient = sessionClient
    self.journalRepository = journalRepository
  }
  public func pushPendingJournalEntries(items: [ReadableItem], pushJournalEntries: Bool = true)
    async throws -> [any Error]
  {
    let items = items.filter { $0.sourceType == .KAVITA }
    guard !items.isEmpty, pushJournalEntries else { return [] }
    return try await sessionClient.pushDirtyJournalEntries(
      items: items, journalRepository: journalRepository, pushJournalEntries: pushJournalEntries)
  }
}
