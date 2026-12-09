import CoreModel
import CoreNetwork
import Foundation

// Port of GrimmoryRemoteJournalPusher.kt.

public protocol GrimmoryJournalSessionClient: Sendable {
  func pushDirtyJournalEntries(
    items: [ReadableItem], journalRepository: any JournalRepository, pushJournalEntries: Bool,
    pushReadingSessions: Bool
  ) async throws -> [any Error]
}
public struct GrimmoryRemoteJournalPusher: Sendable {
  let sessionClient: any GrimmoryJournalSessionClient
  let journalRepository: any JournalRepository
  public init(
    sessionClient: any GrimmoryJournalSessionClient, journalRepository: any JournalRepository
  ) {
    self.sessionClient = sessionClient
    self.journalRepository = journalRepository
  }
  public func pushPendingJournalEntries(
    items: [ReadableItem], pushJournalEntries: Bool = true, pushReadingSessions: Bool = true
  ) async throws -> [any Error] {
    let filtered = items.filter { $0.sourceType == .GRIMMORY }
    if filtered.isEmpty || (!pushJournalEntries && !pushReadingSessions) { return [] }
    return try await sessionClient.pushDirtyJournalEntries(
      items: filtered, journalRepository: journalRepository, pushJournalEntries: pushJournalEntries,
      pushReadingSessions: pushReadingSessions)
  }
}
