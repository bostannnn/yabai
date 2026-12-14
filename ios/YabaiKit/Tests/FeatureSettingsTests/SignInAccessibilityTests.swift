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
    #expect(ready.actionLabel == "Connect")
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
    #expect(busy.actionLabel == "Connecting")
    state.hasStoredSession = true
    #expect(ServerFormOwner.Presentation(state).actionLabel == "Reconnecting")
  }
}
