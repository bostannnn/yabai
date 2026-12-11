import CoreModel
import SwiftUI
import YabaiUI

public enum SmartListEditorDefaults {
  public static let joinWidth: CGFloat = 232
  public static let groupJoinWidth: CGFloat = 120
  public static let matchCoverMinWidth: CGFloat = 104
  public static let matchStripCoverWidth: CGFloat = 88
  /// Retains the Expanded Compose layout calculation; the iPhone draws the strip.
  public static func matchGridColumns(width: CGFloat, gap: CGFloat = AppLayout.gridGap) -> Int {
    max(2, Int((width + gap) / (matchCoverMinWidth + gap)))
  }
  public static func matchGridLimit(width: CGFloat, gap: CGFloat = AppLayout.gridGap) -> Int {
    matchGridColumns(width: width, gap: gap) * MatchRows
  }
}
private let GroupRuleInset =
  AppSettingsDefaults.horizontalPadding + AppSettingsDefaults.iconSize + AppSettingsDefaults.iconGap

struct SmartListRulesPanel: View {
  @Environment(\.appTheme) private var theme
  let state: SmartListEditorState
  var body: some View {
    AppPanel {
      if state.draft.rules.rules.count + state.draft.rules.groups.count > 1 {
        join("Books that match", all: state.draft.rules.matchAll, group: nil)
        AppSettingsRowDivider()
      }
      ForEach(Array(state.draft.rules.rules.enumerated()), id: \.offset) { index, rule in
        ruleRow(
          rule, slot: RuleSlot(group: nil, index: index),
          inset: AppSettingsDefaults.horizontalPadding)
        AppSettingsRowDivider()
      }
      ForEach(Array(state.draft.rules.groups.enumerated()), id: \.offset) { groupIndex, group in
        join(
          state.draft.rules.matchAll ? "And this group" : "Or this group", all: group.matchAll,
          group: groupIndex)
        ForEach(Array(group.rules.enumerated()), id: \.offset) { index, rule in
          AppSettingsRowDivider(
            inset: GroupRuleInset + AppSettingsDefaults.iconSize + AppSettingsDefaults.iconGap)
          ruleRow(rule, slot: RuleSlot(group: groupIndex, index: index), inset: GroupRuleInset)
        }
        AppSettingsRow(
          "Add a rule to the group", icon: .Add,
          onClick: { state.edit(.init(group: groupIndex, index: nil)) }, showChevron: false,
          horizontalInset: GroupRuleInset)
        AppSettingsRowDivider()
      }
      AppSettingsRow(
        "Add rule",
        supporting: state.draft.rules.isEmpty
          ? "Author, genre, tag, mood, pages, status and more" : nil,
        icon: .Add, onClick: { state.edit(.init(group: nil, index: nil)) }, showChevron: false)
      if !state.draft.rules.isEmpty {
        AppSettingsRowDivider()
        AppSettingsRow(
          "Add a group", supporting: "Rules where any one is enough", icon: .Add,
          onClick: { try? state.addGroup() }, showChevron: false)
      }
    }
  }
  private func join(_ title: String, all: Bool, group: Int?) -> some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      HStack {
        Text(title).appTextStyle(DesignTokens.Typography.rowTitle)
        Spacer(minLength: .zero)
        if let group {
          AppIconButton(.Close, label: "Remove the group") { try? state.removeGroup(group) }
        }
      }
      AppSegmentedRow {
        AppSegment(group == nil ? "All of these" : "All", selected: all) {
          setJoin(true, group: group)
        }
        AppSegment(group == nil ? "Any of these" : "Any", selected: !all) {
          setJoin(false, group: group)
        }
      }
    }.padding(AppLayout.inset)
  }
  private func setJoin(_ all: Bool, group: Int?) {
    try? state.setMatchAll(all, group: group)
  }
  private func ruleRow(_ rule: ListRule, slot: RuleSlot, inset: CGFloat) -> some View {
    AppSettingsRow(
      rule.field.label, supporting: state.ruleLine(rule), icon: rule.field.listIcon,
      onClick: { state.edit(slot) }, showChevron: false,
      supportingColor: state.draft.onServer != nil && rule.field.onDeviceOnly
        ? theme.colors.error.color : nil, horizontalInset: inset,
      trailing: {
        AppIconButton(.Close, label: "Remove the \(rule.field.label) rule") {
          try? state.removeRule(slot)
        }
      })
  }
}
extension ListRuleField {
  var listIcon: AppIcons {
    switch self {
    case .Genre, .Tag, .Mood: .Sell
    case .Pages: .MenuBook
    case .Status: .Checklist
    case .Published, .LastRead, .Added: .History
    case .Series, .Shelf: .CollectionsBookmark
    case .Downloaded: .Download
    case .Source: .Cloud
    case .Format, .Library: .Folder
    case .Author, .Language, .Publisher: .Description
    }
  }
}
extension SmartListEditorState {
  func ruleLine(_ rule: ListRule) -> String {
    if draft.onServer != nil && rule.field.onDeviceOnly {
      return "\(rule.phrase()) · lists on this device only"
    }
    if let count = ruleCounts[rule] {
      return
        "\(rule.phrase()) · \(appCount(Int32(clamping: count))) \(count == 1 ? "book" : "books")"
    }
    return rule.phrase()
  }
}
struct SmartListMatches: View {
  let state: SmartListEditorState
  let cover: ListCover
  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      AppSectionHeading(
        "Matches",
        count: state.draft.rules.isEmpty ? nil : appCount(Int32(clamping: state.matches.count)))
      if state.draft.rules.isEmpty {
        AppPanel {
          AppSettingsRow("No rules yet", supporting: "Add a rule and the books it picks show here.")
        }
      } else if state.matches.isEmpty {
        AppPanel {
          AppSettingsRow(
            "No book fits every rule",
            supporting: state.emptiedBy.map {
              "Without “\($0.first.field.label): \($0.first.phrase())”, \(appCount(Int32(clamping: $0.second))) \($0.second == 1 ? "book" : "books") would match."
            } ?? "Take a rule out, or match any of them instead of all.")
        }
      } else {
        Text("Worked out from what this device knows").appTextStyle(
          DesignTokens.Typography.bodyMedium)
        ScrollView(.horizontal) {
          HStack(spacing: AppLayout.headingGap) {
            ForEach(state.matchItems, id: \.self) { item in
              cover(item).frame(
                width: SmartListEditorDefaults.matchStripCoverWidth,
                height: SmartListEditorDefaults.matchStripCoverWidth * 1.5)
            }
          }
        }
        if state.matches.count > state.matchItems.count {
          Text(
            "and \(appCount(Int32(clamping: state.matches.count - state.matchItems.count))) more"
          ).appTextStyle(DesignTokens.Typography.bodyMedium)
        }
      }
    }
  }
}
