import CoreModel
import Foundation
import Testing

@testable import FeatureSettings

struct ServerConnectionFormTest {
  @Test("a server that does not answer is said plainly and keeps its error for Details")
  func unreachableServer() {
    let raw = "Sync failed: Failed to connect to localhost/127.0.0.1:8820"
    #expect(serverProblem(.GRIMMORY, raw, signedIn: true) ==
      ServerProblem("Can't reach Grimmory. Showing what's on this device.", details: raw))
    #expect(serverProblem(.KAVITA, raw, signedIn: false) ==
      ServerProblem("Can't reach Kavita. Check the address, and that the server is on.", details: raw))
    #expect(serverProblem(.KAVITA, "Wrong password", signedIn: false) == ServerProblem("Wrong password"))
    #expect(serverProblem(.KAVITA, "Network lost", signedIn: true, unreachable: true).details == "Network lost")
    for message in ["Unable to resolve host", "CONNECTION REFUSED", "Timeout", "Timed out", "Unreachable"] {
      #expect(serverProblem(.KAVITA, message, signedIn: true).details == message)
    }
  }

  @MainActor @Test func localizedTransportProblemFollowsTheMessage() {
    for signedIn in [false, true] {
      var connection = RemoteSourceConnectionUiState(source: .KAVITA, hasStoredSession: signedIn,
                                                      message: "Ошибка", isError: true)
      connection.unreachable = true
      let problem = ServerFormOwner.Presentation(connection).problem
      #expect(problem?.details == "Ошибка")
      #expect(problem?.text == (signedIn ? "Can't reach Kavita. Showing what's on this device." :
                                  "Can't reach Kavita. Check the address, and that the server is on."))
      connection.message = "Wrong password"
      #expect(ServerFormOwner.Presentation(connection).problem == ServerProblem("Wrong password"))
    }
  }

  @Test("remote source connection states start with empty addresses")
  func test1() {
    let kavita = RemoteSourceConnectionUiState(source: .KAVITA)
    let grimmory = RemoteSourceConnectionUiState(source: .GRIMMORY)
    #expect(kavita.baseUrl == "")
    #expect(kavita.backupBaseUrl == "")
    #expect(grimmory.baseUrl == "")
    #expect(grimmory.backupBaseUrl == "")
  }
  @Test("sync button stays hidden until a stored session exists")
  func test2() {
    let actionState = buildServerConnectionActionState(
      state: formState(hasStoredSession: false, isConnecting: false))
    #expect(!actionState.showSyncButton)
    #expect(actionState.activeAction == nil)
    #expect(!actionState.canSync)
  }
  @Test("stored session connect uses explicit connect action")
  func test3() {
    let actionState = buildServerConnectionActionState(
      state: formState(hasStoredSession: true, isConnecting: true, activeAction: .connect))
    #expect(actionState.showSyncButton)
    #expect(actionState.activeAction == .connect)
    #expect(!actionState.canSync)
  }
  @Test("sync button spinner only appears during explicit sync")
  func test4() {
    let actionState = buildServerConnectionActionState(
      state: formState(hasStoredSession: true, isConnecting: true, activeAction: .sync))
    #expect(actionState.activeAction == .sync)
    #expect(!actionState.canSync)
  }
  @Test("full sync button spinner only appears during explicit full sync")
  func test5() {
    let actionState = buildServerConnectionActionState(
      state: formState(hasStoredSession: true, isConnecting: true, activeAction: .fullSync))
    #expect(actionState.activeAction == .fullSync)
    #expect(!actionState.canSync)
  }
  @Test("stored session can sync when idle")
  func test6() {
    let actionState = buildServerConnectionActionState(
      state: formState(hasStoredSession: true, isConnecting: false))
    #expect(actionState.canSync)
  }
}

private func formState(
  hasStoredSession: Bool, isConnecting: Bool, activeAction: ServerConnectionAction? = nil,
  password: String = ""
) -> ServerConnectionFormState {
  ServerConnectionFormState(
    displayName: "Server", baseUrl: "https://server.example", backupBaseUrl: "", username: "user",
    password: password, hasStoredSession: hasStoredSession, isConnecting: isConnecting,
    activeAction: activeAction, syncProgressFraction: nil, syncProgressLabel: nil, message: nil,
    isError: false, canConnect: true)
}
