import CoreModel
import SwiftUI
import YabaiUI

/// The servers as an open page reads them. SwiftUI drops a page's refresh when it comes while the page above slides
/// off, which is just when leaving a form restores the saved server; a page that only had what its screen handed it
/// would go on showing the old one. Reading them here, the page refreshes itself.
@MainActor @Observable final class LiveServers {
  private(set) var entries: [SourceSettingsEntry]?

  func follow(_ servers: [SourceSettingsEntry]) { entries = servers }

  /// `handed` stands in until the screen has been on once.
  func all(_ handed: [SourceSettingsEntry]) -> [SourceSettingsEntry] { entries ?? handed }

  func entry(_ source: SourceType?, handed: [SourceSettingsEntry]) -> SourceSettingsEntry? {
    all(handed).first { $0.sourceType == source }
  }
}

extension SourceSettingsEntry {
  /// All a page shows of a server. The actions are left out: they do the same thing every time.
  struct Shown: Equatable {
    let source: SourceType
    let connection: RemoteSourceConnectionUiState
    let connectivity: SourceConnectivityState
    let directions: [ReadingDirectionLibraryUiState]
    let modes: [ReaderModeLibraryUiState]
    let lastSync: Int64?
  }

  var shown: Shown {
    Shown(
      source: sourceType, connection: connection, connectivity: connectivity,
      directions: readingDirectionLibraries, modes: readerModeLibraries, lastSync: lastSyncedAtEpochMillis)
  }
}

extension View {
  func feeds(_ live: LiveServers, _ servers: [SourceSettingsEntry]) -> some View {
    onLatest(of: servers.map(\.shown), initial: true) { live.follow(servers) }
  }
}
