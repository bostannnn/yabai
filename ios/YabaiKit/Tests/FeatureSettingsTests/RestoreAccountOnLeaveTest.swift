import CoreModel
import Synchronization
import Testing

@testable import FeatureSettings

@MainActor struct RestoreAccountOnLeaveTest {
  private let owner = RestoreAccountOwner()
  private let account = SettingsPage.sourceDetail(.KAVITA, .account)

  private final class Restores: Sendable {
    let count = Mutex(0)
    var value: Int { count.withLock { $0 } }
  }

  private func entry(_ restores: Restores, connecting: Bool = false) -> SourceSettingsEntry {
    var entry = screenServer(stored: true)
    entry.connection.isConnecting = connecting
    entry.actions.onCancelConnect = { restores.count.withLock { $0 += 1 } }
    return entry
  }

  @Test("back to the server and leaving Settings both restore it once")
  func leaving() {
    let restores = Restores()
    let sources = { [entry(restores)] }
    owner.update(page: account, inSettings: true, sources: sources)
    #expect(restores.value == 0)
    owner.update(page: .source(.KAVITA), inSettings: true, sources: sources)
    #expect(restores.value == 1)
    owner.update(page: .source(.KAVITA), inSettings: false, sources: sources)
    #expect(restores.value == 1, "the form was already left")

    owner.update(page: account, inSettings: true, sources: sources)
    owner.update(page: account, inSettings: false, sources: sources)
    #expect(restores.value == 2)
  }

  @Test("leaving Settings lets a sign-in finish, and going back to the server ends it")
  func signingIn() {
    let restores = Restores()
    let sources = { [entry(restores, connecting: true)] }
    owner.update(page: account, inSettings: true, sources: sources)
    owner.update(page: nil, inSettings: false, sources: sources)
    #expect(restores.value == 0)
    owner.update(page: account, inSettings: true, sources: sources)
    owner.update(page: .source(.KAVITA), inSettings: true, sources: sources)
    #expect(restores.value == 1)
  }

  @Test("staying on the form keeps what was typed, and other pages have nothing to restore")
  func staying() {
    let restores = Restores()
    let sources = { [entry(restores)] }
    for page in [SettingsPage.sourceDetail(.KAVITA, .covers), .theme, account, account] {
      owner.update(page: page, inSettings: true, sources: sources)
    }
    #expect(restores.value == 0)
  }
}
