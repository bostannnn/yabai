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
    /// What went wrong, or else what is going on. The advice is about the form: check the address.
    let problem: ServerProblem?
    let line: String?
    let button: String
    let connecting: Bool
    func submitPassword(_ connect: () -> Void) {
      if state.canConnect { connect() }
    }
    /// The first launch asks for the address and the account only; the name is the server's until you change it.
    init(_ connection: RemoteSourceConnectionUiState, firstLaunch: Bool = false) {
      serverExample = connection.source == .GRIMMORY ? "http://192.168.1.10:6060" : "http://192.168.1.10:5000"
      state = connection.toFormState()
      fields = Field.allCases.filter { !firstLaunch || $0 != .name }
      problem = connection.isError ? connection.message.map {
        serverProblem(connection.source, $0, signedIn: false, unreachable: connection.unreachable)
      } : nil
      line = connection.isError ? nil : connection.message
      button = state.isError ? "Try again" : state.hasStoredSession ? "Reconnect" : "Connect"
      connecting = buildServerConnectionActionState(state: state).activeAction == .connect
    }
  }
}

/// Address and account in one column, then the one button that signs in. While it does, the button gives way to
/// the wait and Cancel; when it fails, the reason stands over Try again.
struct ServerConnectionForm: View {
  let model: ServerFormOwner.Presentation
  let actions: RemoteSourceSettingsActions
  let connect: () -> Void
  var cancel: () -> Void = {}
  @State private var backup = false
  @State private var owner = ServerFormOwner()

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      ForEach(model.fields, id: \.self) { value in
        if value != .backup {
          field(value)
        } else if backup || !model.state.backupBaseUrl.isEmpty {
          VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            field(.backup)
            SettingsPageLine(
              "Yabai tries this address when the first one doesn't answer.", style: DesignTokens.Typography.bodySmall)
          }
        } else {
          AppButton(enabled: !model.state.isConnecting, kind: .text, horizontalPadding: .zero, action: { backup = true }) {
            HStack(spacing: AppLayout.headingGap) {
              AppIcon(.Add, size: AppLayout.fieldIcon)
              Text("Add backup URL")
            }
          }.minimumTouchTarget().accessibilityLabel("Add backup URL")
        }
      }
      if let problem = model.problem {
        ServerProblemText(problem: problem)
      } else if let line = model.line {
        SettingsPageLine(line)
      }
      if model.connecting {
        AppProgressBar(fraction: nil)
        LoopSecondaryAction("Cancel", action: cancel)
      } else {
        LoopPrimaryAction(model.button, icon: .Cloud, enabled: model.state.canConnect, action: connect)
          .padding(.top, AppLayout.headingGap)
      }
    }.frame(maxWidth: LoopSettingsLayout.formWidth, alignment: .leading)
  }

  private func field(_ field: ServerFormOwner.Field) -> some View {
    DraftedField(field.binding(model.state, actions)) { text in
      LoopNameField(
        field.rawValue, value: text,
        placeholder: field == .server ? model.serverExample : field.placeholder(model.state),
        enabled: !model.state.isConnecting,
        secure: field == .password && !owner.passwordVisible,
        contentType: field.contentType,
        onSubmit: { if field == .password { model.submitPassword(connect) } },
        trailing: { if field == .password { reveal } })
    }
  }

  private var reveal: some View {
    AppButton(enabled: ServerFormOwner.canReveal(model.state), kind: .text, horizontalPadding: .zero,
              action: { owner.togglePassword(model.state) }) {
      Text(owner.passwordVisible ? "Hide" : "Show")
        .frame(minWidth: AppLayout.minimumTouch, minHeight: AppLayout.minimumTouch, alignment: .trailing)
    }.accessibilityLabel(owner.revealLabel).fixedSize()
  }
}
