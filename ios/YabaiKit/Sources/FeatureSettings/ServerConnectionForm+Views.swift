import SwiftUI
import YabaiUI

@MainActor @Observable final class ServerFormOwner {
  private(set) var passwordVisible = false

  var revealLabel: String { passwordVisible ? "Hide password" : "Show password" }

  func togglePassword(_ state: ServerConnectionFormState) {
    if Self.canReveal(state) { passwordVisible.toggle() }
  }
  static func canReveal(_ state: ServerConnectionFormState) -> Bool {
    !state.isConnecting && !state.password.isEmpty
  }

  enum Field: String, CaseIterable {
    case name = "Name"
    case server = "Server URL"
    case backup = "Backup URL"
    case username = "Username"
    case password = "Password"
    var contentType: AppTextContentType? {
      switch self {
      case .name: nil
      case .server, .backup: .URL
      case .username: .username
      case .password: .password
      }
    }
    func placeholder(_ state: ServerConnectionFormState) -> String {
      switch self {
      case .backup: "https://books.example.com"
      case .password where state.hasStoredSession: "Saved"
      default: ""
      }
    }
    func binding(_ state: ServerConnectionFormState, _ actions: RemoteSourceSettingsActions)
      -> Binding<String>
    {
      switch self {
      case .name: Binding(get: { state.displayName }, set: actions.onDisplayNameChanged)
      case .server: Binding(get: { state.baseUrl }, set: actions.onBaseUrlChanged)
      case .backup: Binding(get: { state.backupBaseUrl }, set: actions.onBackupBaseUrlChanged)
      case .username: Binding(get: { state.username }, set: actions.onUsernameChanged)
      case .password: Binding(get: { state.password }, set: actions.onPasswordChanged)
      }
    }
  }

  struct Presentation {
    let serverExample: String
    let state: ServerConnectionFormState
    let fields: [Field]
    let fullWidth: Bool
    let problem: ServerProblem?
    let status: String
    let button: String
    let connecting: Bool
    var actionLabel: String {
      connecting ? (state.hasStoredSession ? "Reconnecting" : "Connecting") : button
    }
    func submitPassword(_ connect: () -> Void) {
      if state.canConnect { connect() }
    }
    init(_ connection: RemoteSourceConnectionUiState, firstLaunch: Bool = false) {
      serverExample = connection.source == .GRIMMORY ? "http://192.168.1.10:6060" : "http://192.168.1.10:5000"
      state = connection.toFormState()
      fields = Field.allCases.filter { !firstLaunch || $0 != .name }
      fullWidth = firstLaunch || !state.hasStoredSession
      problem = connection.isError ? connection.message.map {
        serverProblem(connection.source, $0, signedIn: connection.hasStoredSession, unreachable: connection.unreachable)
      } : nil
      status =
        state.message
        ?? (state.hasStoredSession
          ? "Signed in. Reconnect after changing the address or account."
          : "Sign in to sync this server's libraries.")
      button = state.hasStoredSession ? "Reconnect" : "Connect"
      connecting = buildServerConnectionActionState(state: state).activeAction == .connect
    }
  }
}

struct ServerConnectionForm: View {
  let model: ServerFormOwner.Presentation
  let actions: RemoteSourceSettingsActions
  let connect: () -> Void
  var cancel: () -> Void = {}
  @State private var backup = false
  @State private var owner = ServerFormOwner()
  @Environment(\.dynamicTypeSize) private var textSize
  private static let launchHeight: CGFloat = 46

  private var status: some View {
    Group {
      if let problem = model.problem { ServerProblemText(problem: problem) }
      else { SettingsPageLine(model.status) }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }

  private var button: some View {
    AppButton(
      enabled: model.state.canConnect,
      height: model.fullWidth ? Self.launchHeight : AppLayout.buttonHeight, action: connect
    ) {
      if model.connecting { AppButtonSpinner() } else { Text(model.button) }
    }.accessibilityLabel(model.actionLabel)
      .environment(\.appButtonFullWidth, model.fullWidth || textSize > .large)
      .fixedSize(horizontal: !model.fullWidth && textSize <= .large, vertical: false)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.controlInset) {
      ForEach(model.fields, id: \.self) { field in
        if model.fullWidth && field == .backup && !backup && model.state.backupBaseUrl.isEmpty {
          AppButton("Add backup URL", enabled: !model.state.isConnecting, kind: .text, horizontalPadding: .zero) { backup = true }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
          LoopNameField(
            field.rawValue, value: field.binding(model.state, actions),
            placeholder: field == .server ? model.serverExample : field.placeholder(model.state),
            enabled: !model.state.isConnecting,
            secure: field == .password && !owner.passwordVisible,
            contentType: field.contentType,
            onSubmit: { if field == .password { model.submitPassword(connect) } },
            trailing: {
              if field == .password {
                AppButton(enabled: ServerFormOwner.canReveal(model.state), kind: .text, horizontalPadding: .zero,
                          action: { owner.togglePassword(model.state) }) {
                  Text(owner.passwordVisible ? "Hide" : "Show")
                    .frame(minWidth: AppLayout.minimumTouch, minHeight: AppLayout.minimumTouch, alignment: .trailing)
                }.accessibilityLabel(owner.revealLabel).fixedSize()
              }
            })
        }
      }
      if model.fullWidth {
        if model.state.message != nil { status }
        if model.connecting {
          AppButton("Cancel", kind: .text, horizontalPadding: .zero, action: cancel)
        } else {
          LoopPrimaryAction(
            model.state.isError ? "Try again" : model.button, icon: .Cloud,
            enabled: model.state.canConnect, action: connect)
        }
      } else if model.connecting {
        status
        AppButton("Cancel", kind: .text, horizontalPadding: .zero, action: cancel)
      } else if textSize > .large {
        status
        button.padding(.top, AppLayout.smallGap)
      } else {
        HStack(spacing: AppLayout.controlInset) {
          status
          button
        }.padding(.top, AppLayout.smallGap)
      }
    }.padding(.vertical, model.fullWidth ? .zero : AppLayout.inset)
  }
}
