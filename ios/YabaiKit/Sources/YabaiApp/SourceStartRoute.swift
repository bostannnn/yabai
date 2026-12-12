import AppCore
import CoreModel
import FeatureNavigation
import FeatureSettings
import SwiftUI

struct SourceStartRequest: Hashable, Sendable {
  let mode: SourceStartMode
  var server: SourceType? = nil
  var saved: String {
    (mode == .firstLaunch ? "FirstLaunch:" : "AddSource:") + (server?.rawValue ?? "")
  }
}

enum InvalidStartRequest: Error { case missingSeparator, unknownMode }

func restoreSourceStartRequest(_ saved: String) throws -> SourceStartRequest? {
  if saved.isEmpty { return nil }
  let parts = saved.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
  guard let name = parts.first, parts.count == 2, let value = parts.last else {
    throw InvalidStartRequest.missingSeparator
  }
  let server = SourceType.allCases.first { textEquals($0.rawValue, String(value)) }
  if !value.isEmpty && server == nil { return nil }
  let mode: SourceStartMode
  if textEquals(String(name), "FirstLaunch") {
    mode = .firstLaunch
  } else if textEquals(String(name), "AddSource") {
    mode = .addSource
  } else {
    throw InvalidStartRequest.unknownMode
  }
  return .init(mode: mode, server: server)
}

@MainActor @Observable final class SourceStartRoute {
  private let preferences: UserDefaults?
  private(set) var resolved: Bool
  var request: SourceStartRequest?

  init(preferences: UserDefaults? = UserDefaults(suiteName: "first_launch"), saved: String? = nil) {
    self.preferences = preferences
    resolved = preferences?.bool(forKey: "done") == true
    // First launch always goes through the current session gate.
    if let saved, let restored = try? restoreSourceStartRequest(saved), restored.mode == .addSource
    {
      request = restored
      resolved = true
    }
  }

  func resolve(_ ui: AppUiState) {
    guard !resolved else { return }
    // Unknown Keychain state is not an empty set of servers.
    if ui.orderedRemoteConnections().contains(where: \.hasStoredSession) { resolved = true }
    guard !resolved, let servers = knownConnectedServers(sessions: ui.serverSessions) else {
      return
    }
    resolved = true
    if servers.isEmpty { request = .init(mode: .firstLaunch) }
  }

  func markDone() { preferences?.set(true, forKey: "done") }
  func finish() {
    markDone()
    resolved = true
    request = nil
  }
}

struct SourceStartHost: View {
  let frame: PhoneFrame
  let request: SourceStartRequest

  var body: some View {
    let owner = frame.graph.owner
    SourceStartFlow(
      mode: request.mode, servers: frame.servers(settings: false),
      onImportFile: {
        frame.start.finish()
        owner.openLibrarySource(.LOCAL)
        frame.files.present()
      },
      onServerConnected: { source in
        frame.start.markDone()
        let ui = owner.uiState
        if ui.navigationConnectedServers.allSatisfy({ $0 == source }) {
          owner.reorderSources([source] + ui.sourceOrder.filter { $0 != source })
        }
      },
      onOpenLibrary: {
        frame.start.finish()
        owner.openLibrarySource($0)
      },
      onClose: {
        frame.start.finish()
        if request.mode == .firstLaunch { owner.openLibrarySource(.LOCAL) }
      }, initialServer: request.server)
  }
}
