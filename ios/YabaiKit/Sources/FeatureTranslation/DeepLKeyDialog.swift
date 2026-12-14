import CoreModel
import SwiftUI
import YabaiUI

@MainActor @Observable
final class DeepLKeyDialogState {
  private let account: DeepLAccount
  private(set) var hasKey: Bool
  private(set) var key = ""
  private(set) var checking = false
  enum Problem: Equatable {
    case validation(DeepLFailure)
    case storage
  }
  private(set) var problem: Problem?
  var canSave: Bool { !checking && nonblank(key) != nil }
  var supporting: String {
    switch problem {
    case .validation(let failure): TranslationCopy.keyProblem(failure: failure)
    case .storage: TranslationCopy.DeepLKeySaveFailed
    case nil: TranslationCopy.DeepLKeyWhere
    }
  }

  init(account: DeepLAccount, hasKey: Bool) {
    self.account = account
    self.hasKey = hasKey
  }

  func observe() async {
    do {
      for try await value in account.state where value.loaded { hasKey = value.hasKey }
    } catch { return }  // A CurrentValueFlow only terminates on cancellation.
  }

  func edit(_ text: String) {
    guard !checking else { return }
    key = text
    problem = nil
  }

  func beginCheck() {
    guard canSave else { return }
    checking = true
    problem = nil
  }

  func save(onDismiss: () -> Void) async {
    guard checking else { return }
    defer { checking = false }
    do {
      try Task.checkCancellation()
      let failure = try await account.checkAndSaveKey(key)
      try Task.checkCancellation()
      if let failure { problem = .validation(failure) } else { onDismiss() }
    } catch {
      guard !Task.isCancelled, !isCancellation(error) else { return }
      problem = error is DeepLAccount.KeyWriteFailure ? .storage : .validation(.Other)
    }
  }

  func remove(onDismiss: () -> Void) {
    guard hasKey && !checking else { return }
    account.removeKey()
    onDismiss()
  }
}

/// Card content for the kit modal. The presenter also gates escape and outside dismissal while checking.
public struct DeepLKeyDialog: View {
  @State private var state: DeepLKeyDialogState
  private let onDismissRequest: () -> Void
  @Environment(\.appTheme) private var theme

  public init(account: DeepLAccount, hasKey: Bool, onDismissRequest: @escaping () -> Void) {
    _state = State(initialValue: .init(account: account, hasKey: hasKey))
    self.onDismissRequest = onDismissRequest
  }

  init(state: DeepLKeyDialogState, onDismissRequest: @escaping () -> Void) {
    _state = State(initialValue: state)
    self.onDismissRequest = onDismissRequest
  }

  public var body: some View {
    AppDialogCard(TranslationCopy.DeepLDialogTitle) {
      VStack(alignment: .leading, spacing: AppLayout.gridGap) {
        Text(TranslationCopy.DeepLDialogBody).appTextStyle(DesignTokens.Typography.bodyMedium)
        AppTextField(
          TranslationCopy.ApiKey, value: Binding(get: { state.key }, set: state.edit),
          supportingText: state.supporting, enabled: !state.checking, isError: state.problem != nil,
          focusRequest: true, labelBackground: theme.colors[.surfaceContainerHigh].color,
          singleLine: true, onSubmit: state.beginCheck
        )
        .autocorrectionDisabled().submitLabel(.done)
        #if os(iOS)
          .textInputAutocapitalization(.never).keyboardType(.asciiCapable)
        #endif
        Text(TranslationCopy.DeepLPrivacy).appTextStyle(DesignTokens.Typography.bodySmall)
          .foregroundStyle(theme.colors[.onSurfaceVariant].color)
        if state.hasKey {
          AppTextButton(TranslationCopy.RemoveKey, enabled: !state.checking) {
            state.remove(onDismiss: onDismissRequest)
          }
        }
      }
    } actions: {
      AppDialogDismissButton(
        TranslationCopy.Cancel, enabled: !state.checking, onClick: onDismissRequest)
      if state.checking {
        AppButtonSpinner()
      } else {
        AppDialogConfirmButton(
          TranslationCopy.CheckAndSave, enabled: state.canSave, onClick: state.beginCheck)
      }
    }
    .task { await state.observe() }
    .task(id: state.checking) {
      if state.checking { await state.save(onDismiss: onDismissRequest) }
    }
  }
}

extension View {
  func deepLKeyDialog(_ dialog: Binding<DeepLKeyDialogState?>) -> some View {
    appDialog(
      isPresented: Binding(
        get: { dialog.wrappedValue != nil },
        set: { visible in
          if !visible && dialog.wrappedValue?.checking != true { dialog.wrappedValue = nil }
        }), dismissOnOutside: dialog.wrappedValue?.checking != true
    ) {
      if let owner = dialog.wrappedValue {
        DeepLKeyDialog(state: owner) { dialog.wrappedValue = nil }
      }
    }
  }
}
