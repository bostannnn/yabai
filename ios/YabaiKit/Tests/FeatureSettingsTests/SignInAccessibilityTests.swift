import Testing
@testable import FeatureSettings

@MainActor struct SignInAccessibilityTests {
  @Test func passwordReturnHonorsTheConnectButtonAndKeepsCredentialsOutOfActionLabels() {
    var state = RemoteSourceConnectionUiState(source: .KAVITA, baseUrl: "https://example.org", username: "reader")
    var submits = 0
    ServerFormOwner.Presentation(state).submitPassword { submits += 1 }
    #expect(submits == 0)

    state.password = "sample"
    let ready = ServerFormOwner.Presentation(state)
    ready.submitPassword { submits += 1 }
    #expect(ready.button == "Connect")
    #expect(submits == 1)
    let owner = ServerFormOwner()
    #expect(owner.revealLabel == "Show password")
    owner.togglePassword(ready.state)
    #expect(owner.revealLabel == "Hide password")

    state.isConnecting = true
    state.activeAction = .connect
    let busy = ServerFormOwner.Presentation(state)
    busy.submitPassword { submits += 1 }
    #expect(submits == 1)
    #expect(busy.connecting)
    state.hasStoredSession = true
    state.isConnecting = false
    #expect(ServerFormOwner.Presentation(state).button == "Reconnect")
    state.isError = true
    #expect(ServerFormOwner.Presentation(state).button == "Try again")
  }
}
