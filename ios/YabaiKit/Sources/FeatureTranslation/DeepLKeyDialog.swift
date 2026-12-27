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
    // A secure field may write back its current value on a focus change.
    guard !checking, text != key else { return }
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

/// The secure field stays editable after a refusal. Hold the sheet open while the check is running.
public struct DeepLKeyDialog: View {
  @State private var state: DeepLKeyDialogState
  private let onDismissRequest: () -> Void
  @Environment(\.loopColors) private var colors

  public init(account: DeepLAccount, hasKey: Bool, onDismissRequest: @escaping () -> Void) {
    _state = State(initialValue: .init(account: account, hasKey: hasKey))
    self.onDismissRequest = onDismissRequest
  }

  init(state: DeepLKeyDialogState, onDismissRequest: @escaping () -> Void) {
    _state = State(initialValue: state)
    self.onDismissRequest = onDismissRequest
  }

  public var body: some View {
    AppSheetLayout(
      title: "DeepL key", height: .content,
      headerContent: AnyView(
        AppPanelHeader("DeepL key", onClose: onDismissRequest, contentColor: colors.onBackground)
          .disabled(state.checking)
      )
    ) {
      VStack(alignment: .leading, spacing: AppLayout.gridGap) {
        Text("Enter your DeepL API key to check it before saving.").loopText(LoopType.body)
        AppTextField(
          TranslationCopy.ApiKey, value: Binding(get: { state.key }, set: state.edit),
          supportingText: state.supporting, enabled: !state.checking, isError: state.problem != nil, secure: true,
          focusRequest: true, labelBackground: colors.background,
          singleLine: true, onSubmit: state.beginCheck
        )
        .autocorrectionDisabled().submitLabel(.done)
        #if os(iOS)
          .textInputAutocapitalization(.never).keyboardType(.asciiCapable)
        #endif
        Text(TranslationCopy.DeepLPrivacy).appTextStyle(DesignTokens.Typography.bodySmall)
          .foregroundStyle(colors.muted)
        if state.hasKey {
          AppTextButton(TranslationCopy.RemoveKey, enabled: !state.checking) {
            state.remove(onDismiss: onDismissRequest)
          }
        }
      }
      .foregroundStyle(colors.onBackground)
      .padding(.horizontal, AppLayout.inset)
      .padding(.top, AppLayout.smallGap)
    } primaryAction: {
      VStack(spacing: AppLayout.smallGap) {
        if state.checking {
          AppButtonSpinner()
        } else {
          LoopPrimaryAction(TranslationCopy.CheckAndSave, icon: .ArrowForward, enabled: state.canSave, action: state.beginCheck)
        }
        AppDialogDismissButton(TranslationCopy.Cancel, enabled: !state.checking, onClick: onDismissRequest)
      }
    }
    .environment(\.loopSheet, true)
    .interactiveDismissDisabled(state.checking)
    .appSheetDismissDisabled(state.checking)
    .task { await state.observe() }
    .task(latest: state.checking) {
      if state.checking { await state.save(onDismiss: onDismissRequest) }
    }
  }
}

extension View {
  func deepLKeyDialog(_ dialog: Binding<DeepLKeyDialogState?>) -> some View {
    modifier(AppSheetPresentation(
      isPresented: Binding(
        get: { dialog.wrappedValue != nil },
        set: { visible in
          if !visible && dialog.wrappedValue?.checking != true { dialog.wrappedValue = nil }
        }), height: .content
    ) {
      if let owner = dialog.wrappedValue {
        DeepLKeyDialog(state: owner) { dialog.wrappedValue = nil }
      }
    })
  }
}
