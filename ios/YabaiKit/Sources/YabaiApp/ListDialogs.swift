import AppCore
import CoreModel
import FeatureLists
import SwiftUI
import YabaiUI

struct ListNameDialog: View {
  let servers: [NewListServer]
  var subtitle: String?
  var title = "New list"
  var deviceLine = OnThisDeviceLine
  let create: (String, NewListServer?) -> Void
  let dismiss: () -> Void
  @State private var draft = NewListDialogState()
  @SceneStorage("lists_name_draft") private var saved: Data?

  var body: some View {
    NewListDialog(
      state: draft, subtitle: subtitle, title: title, onDeviceLine: deviceLine,
      onCreate: create, onDismiss: dismiss
    )
    .onAppear {
      if let saved,
        let snapshot = try? JSONDecoder().decode(NewListDialogState.Snapshot.self, from: saved)
      {
        draft = NewListDialogState(servers: servers, saved: snapshot)
        draft.appear()
      }
    }
    .onChange(of: [textKey(draft.name), draft.chosen.map(textKey)]) {
      saved = try? JSONEncoder().encode(draft.save())
    }
    .onDisappear { saved = nil }
    .onChange(of: servers, initial: true) { draft.update(servers: servers) }
  }
}

struct SmartSourceDialog: View {
  let sources: [SourceType]
  let pick: (SourceType) -> Void
  let dismiss: () -> Void
  @State private var choice: SmartListSourceChoice
  @SceneStorage("lists_smart_source") private var picked: String?
  init(sources: [SourceType], pick: @escaping (SourceType) -> Void, dismiss: @escaping () -> Void) {
    self.sources = sources
    self.pick = pick
    self.dismiss = dismiss
    _choice = State(initialValue: SmartListSourceChoice(sources: sources))
  }
  var body: some View {
    AppDialogCard(
      "New smart list",
      subtitle: "Which library are its books from? You pick the filters next, in that library."
    ) {
      VStack(spacing: AppLayout.headingGap / 2) {
        ForEach(sources, id: \.self) { source in
          let selected = choice.picked == source
          AppSettingsRow(
            source.displayName(), onClick: { choice.picked = source },
            selected: selected, showChevron: false,
            horizontalInset: AppLayout.inset + AppLayout.headingGap / 2,
            leading: { AppRoundCheck(checked: selected) }
          )
          .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl))
        }
      }
    } actions: {
      AppDialogDismissButton("Cancel", onClick: dismiss)
      AppDialogConfirmButton("Next", enabled: choice.canContinue) { choice.next(pick) }
    }
    .onAppear { if let picked { choice.picked = SourceType(rawValue: picked) } }
    .onChange(of: choice.picked) { picked = choice.picked?.rawValue }
    .onDisappear { picked = nil }
  }
}
