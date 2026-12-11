import CoreModel
import SwiftUI
import YabaiUI

public struct SmartListEditor: View {
  @Environment(\.appTheme) private var theme
  @Bindable private var state: SmartListEditorState
  private let contentTopInset: CGFloat
  private let cover: ListCover
  private let onDelete: () -> Void
  @State private var sortOpen = false
  @State private var limitOpen = false
  public init(
    state: SmartListEditorState, contentTopInset: CGFloat,
    cover: @escaping ListCover = libraryListCover, onDelete: @escaping () -> Void
  ) {
    self.state = state
    self.contentTopInset = contentTopInset
    self.cover = cover
    self.onDelete = onDelete
  }
  public var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
        AppTextField(
          "Name",
          value: Binding(
            get: { state.draft.name }, set: { name in try? state.change { $0.name = name } }),
          focusRequest: state.nameFocus, onFocusChanged: state.setNameFocus, singleLine: true)
        keepIt
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
          AppGroupLabel(
            "Rules",
            count: state.draft.rules.isEmpty
              ? nil : "\(appCount(Int32(clamping: state.matches.count))) match")
          SmartListRulesPanel(state: state)
          if let server = state.draft.onServer, !state.draft.rules.fitsMagicShelf {
            Text(
              "Downloaded and Source work only for lists on this device: take them out to keep this on \(server.displayName())."
            )
            .appTextStyle(DesignTokens.Typography.bodyMedium).foregroundStyle(
              theme.colors.error.color)
          }
        }
        SmartListMatches(state: state, cover: cover)
        orderSection
        if state.canDelete {
          AppTextButton("Delete \(state.noun)", destructive: true) { state.confirmDelete = true }
        }
      }.padding(.horizontal, appGutter()).padding(.top, contentTopInset + AppLayout.contentTop)
        .padding(.bottom, AppLayout.contentBottom)
    }.task(id: state.analysisRevision) { try? await state.evaluateRules() }
      .modifier(
        AppSideSheet(
          isPresented: Binding(
            get: { state.slot != nil }, set: { if !$0 { try? state.closeRule() } }),
          title: state.ruleSheet?.field.label ?? "Add a rule",
          height: state.ruleSheet == nil ? .halfToFull : .content,
          onBack: state.ruleSheet != nil && state.slot?.index == nil
            ? { state.backFromValues() } : nil,
          onDismiss: { try? state.closeRule() },
          content: {
            if let sheet = state.ruleSheet {
              ListRuleValueSheetContent(state: sheet)
            } else {
              ListRulePickerSheetContent(
                onServer: state.draft.onServer, showShelf: !state.shelfNames.isEmpty,
                onPick: state.pick)
            }
          },
          primaryAction: {
            if let sheet = state.ruleSheet {
              ListRuleValueSheetFooter(state: sheet) { try? state.saveRule() }
            }
          })
      )
      .appDialog(isPresented: $state.confirmDelete) {
        AppDialogCard(
          "Delete “\(state.draft.name)”?",
          subtitle: state.draft.onServer.map {
            "The magic shelf goes from \($0.displayName()) too; its books stay in your library."
          } ?? "The list goes; its books stay in your library."
        ) {
        } actions: {
          AppDialogDismissButton("Cancel") { state.confirmDelete = false }
          AppDialogConfirmButton("Delete", destructive: true) {
            state.confirmDelete = false
            onDelete()
          }
        }
      }
  }
  private var orderSection: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      AppGroupLabel("Order")
      AppPanel {
        AppMenu(expanded: $sortOpen) {
          AppSettingsRow(
            "Sort by", value: state.draft.order.sortLabel(), onClick: { sortOpen = true })
        } content: {
          ForEach([UserListOrder.DateAdded, .Title, .Published], id: \.self) { order in
            AppMenuChoiceItem(order.sortLabel(), selected: state.draft.order == order) {
              sortOpen = false
              try? state.change { $0.order = order }
            }
          }
        }
        if state.draft.onServer == nil {
          AppSettingsRowDivider()
          AppMenu(expanded: $limitOpen) {
            AppSettingsRow(
              "How many", value: state.draft.limit.map(String.init) ?? "Every match",
              onClick: { limitOpen = true })
          } content: {
            ForEach(SmartListLimits, id: \.self) { limit in
              AppMenuChoiceItem(
                limit.map(String.init) ?? "Every match", selected: state.draft.limit == limit
              ) {
                limitOpen = false
                try? state.change { $0.limit = limit }
              }
            }
          }
        }
      }
    }
  }
  @ViewBuilder private var keepIt: some View {
    if state.canChoosePlace {
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        AppGroupLabel("Keep it")
        AppPanel {
          KeepItRow(
            title: "On this device",
            line: "Books from every source, by what this device knows about them.",
            selected: state.draft.onServer == nil
          ) { try? state.keep(on: nil) }
          ForEach(state.servers, id: \.self) { server in
            AppSettingsRowDivider()
            KeepItRow(
              title: "On \(server.displayName())",
              line:
                "A magic shelf, also in \(server.displayName())'s web app. \(server.displayName()) books only.",
              selected: state.draft.onServer == server
            ) { try? state.keep(on: server) }
          }
        }
      }
    } else if let server = state.draft.onServer {
      Text(
        "A \(server.displayName()) magic shelf: \(server.displayName()) picks its books by these rules, and its web app shows it too."
      ).appTextStyle(DesignTokens.Typography.bodyMedium)
    }
  }
}
public struct SmartListEditorToolbarItems: View {
  let state: SmartListEditorState
  let onCancel: () -> Void, onSave: (SmartListDraft) -> Void
  public init(
    state: SmartListEditorState, onCancel: @escaping () -> Void,
    onSave: @escaping (SmartListDraft) -> Void
  ) {
    self.state = state
    self.onCancel = onCancel
    self.onSave = onSave
  }
  public var body: some View {
    AppTextButton("Cancel", action: onCancel)
    AppButton(state.draft.isNew ? "Create" : "Done", enabled: state.canSave) { onSave(state.draft) }
  }
}
