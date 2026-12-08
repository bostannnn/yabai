import CoreModel
import Foundation
import Testing

@testable import FeatureSettings

struct ServerConnectionFormTest {
  @Test("remote source connection states use default server addresses")
  func test1() {
    let kavita = RemoteSourceConnectionUiState(source: .KAVITA)
    let grimmory = RemoteSourceConnectionUiState(source: .GRIMMORY)
    let stump = RemoteSourceConnectionUiState(source: .STUMP)
    #expect(kavita.baseUrl == "http://192.168.50.60:5000/")
    #expect(kavita.backupBaseUrl == "http://100.84.32.88:5000/")
    #expect(grimmory.baseUrl == "http://192.168.50.60:6060/")
    #expect(grimmory.backupBaseUrl == "http://100.84.32.88:6060/")
    #expect(stump.baseUrl == "http://192.168.50.60:10801/")
    #expect(stump.backupBaseUrl == "http://100.84.32.88:10801/")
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
