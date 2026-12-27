import CoreModel
import SwiftUI
import YabaiUI

public struct SmartListEditor: View {
  @Environment(\.appTheme) private var theme
  @Bindable private var state: SmartListEditorState
  private let contentTopInset: CGFloat
  private let cover: ListCover
  private let onDelete: () -> Void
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
      VStack(alignment: .leading, spacing: AppLayout.gridGap) {
        LoopNameField(
          "Name",
          value: Binding(
            get: { state.draft.name }, set: { name in try? state.change { $0.name = name } }),
          readingTitle: true, focusRequest: state.nameFocus, onFocusChanged: state.setNameFocus)
        keepIt
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
          if state.draft.rules.isEmpty { AppGroupLabel("Rules") }
          SmartListRulesPanel(state: state)
          if let server = state.draft.onServer, !state.draft.rules.fitsMagicShelf {
            Text(
              "Downloaded and Source work only for lists on this device: take them out to keep this on \(server.displayName())."
            )
            .loopText(DesignTokens.Typography.bodyMedium).foregroundStyle(
              theme.colors.error.color)
          }
        }
        orderSection
        SmartListMatches(state: state, cover: cover)
        if state.canDelete {
          AppTextButton("Delete \(state.noun)", destructive: true) { state.confirmDelete = true }
        }
      }.padding(.horizontal, appGutter()).padding(.top, contentTopInset + AppLayout.contentTop)
        .padding(.bottom, AppLayout.contentBottom)
    }.task(latest: state.analysisRevision) { try? await state.evaluateRules() }
      .modifier(
        AppSideSheet(
          isPresented: Binding(
            get: { state.slot != nil }, set: { if !$0 { try? state.closeRule() } }),
          title: state.ruleSheet?.field.label ?? "Add a rule",
          height: state.ruleSheet == nil ? .halfToFull : .content,
          onBack: state.ruleSheet != nil && state.slot?.index == nil
            ? { state.backFromValues() } : nil,
          onDismiss: { try? state.closeRule() }, loop: true,
          content: {
            if let sheet = state.ruleSheet {
              ListRuleValueSheetContent(state: sheet, cover: cover)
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
          ListDeleteActions(cancel: { state.confirmDelete = false }) {
            state.confirmDelete = false
            onDelete()
          }
        }
      }
  }
  private var orderSection: some View {
    VStack(spacing: .zero) {
      AppSettingsRowDivider(inset: .zero)
      if state.draft.onServer == nil {
        ListEditorChoice(
          title: "Limit", options: SmartListLimits, selected: state.draft.limit,
          label: { $0.map(String.init) ?? "Every match" }
        ) { limit in try? state.change { $0.limit = limit } }
      }
      ListEditorChoice(
        title: "Sort by", options: [.DateAdded, .Title, .Published], selected: state.draft.order,
        label: { $0.sortLabel() }, summary: state.draft.order.label
      ) { order in try? state.change { $0.order = order } }
      AppSettingsRowDivider(inset: .zero)
    }
  }
  @ViewBuilder private var keepIt: some View {
    if state.canChoosePlace {
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        AppGroupLabel("Save to")
        AppPanel {
          KeepItRow(
            title: "On this device",
            line: "Books from every source, by what this device knows about them.",
            selected: state.draft.onServer == nil, local: true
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
      ).loopText(DesignTokens.Typography.bodyMedium)
    }
  }
}
public struct SmartListSaveAction: View {
  @Environment(\.loopColors) private var colors
  let state: SmartListEditorState
  let onSave: () -> Void
  public init(state: SmartListEditorState, onSave: @escaping () -> Void) {
    self.state = state
    self.onSave = onSave
  }
  public var body: some View {
    AppButton(
      enabled: state.canSave, height: AppLayout.iconTouchSize, containerColor: colors.action,
      contentColor: colors.onAction, action: onSave
    ) {
      HStack(spacing: AppLayout.headingGap) {
        Text(state.draft.onServer == nil ? "Save list" : "Save shelf").loopText(LoopType.action)
        AppIcon(.Check, size: AppLayout.fieldIcon)
      }
    }
    .environment(\.appButtonFullWidth, true)
    .padding(.horizontal, appGutter())
    .padding(.vertical, AppLayout.headingGap)
    .background(colors.background)
  }
}
