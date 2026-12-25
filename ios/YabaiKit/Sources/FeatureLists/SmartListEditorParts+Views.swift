import CoreModel
import SwiftUI
import YabaiUI

public enum SmartListEditorDefaults {
  public static let matchCoverMinWidth: CGFloat = 104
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
    VStack(alignment: .leading, spacing: .zero) {
      if state.draft.rules.rules.count + state.draft.rules.groups.count > 1 {
        join("Match rules", all: state.draft.rules.matchAll, group: nil)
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
      if state.draft.rules.isEmpty {
        AppSettingsRow(
          "Add rule", supporting: "Author, genre, tag, mood, pages, status and more",
          icon: .Add, onClick: { state.edit(.init(group: nil, index: nil)) }, showChevron: false)
      } else {
        AppFlowRow {
          AppTextButton(action: { state.edit(.init(group: nil, index: nil)) }) {
            HStack(spacing: AppLayout.headingGap) {
              AppIcon(.Add, size: AppLayout.smallIcon)
              Text("Add rule")
            }
          }
          AppTextButton(action: { try? state.addGroup() }) {
            HStack(spacing: AppLayout.headingGap) {
              AppIcon(.Folder, size: AppLayout.smallIcon)
              Text("Add group")
            }
          }
        }
      }
    }
  }
  private func join(_ title: String, all: Bool, group: Int?) -> some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      HStack {
        Text(title).loopText(DesignTokens.Typography.rowTitle)
        Spacer(minLength: .zero)
        if let group {
          AppIconButton(.Close, label: "Remove the group") { try? state.removeGroup(group) }
        }
      }
      AppSegmentedRow {
        AppSegment("All", selected: all, loop: true) {
          setJoin(true, group: group)
        }
        AppSegment("Any", selected: !all, loop: true) {
          setJoin(false, group: group)
        }
      }
    }.padding(.vertical, AppLayout.headingGap)
  }
  private func setJoin(_ all: Bool, group: Int?) {
    try? state.setMatchAll(all, group: group)
  }
  func ruleRow(_ rule: ListRule, slot: RuleSlot, inset: CGFloat) -> some View {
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
    case .LastRead: .Clock
    case .Published, .Added: .Date
    case .Series, .Shelf: .CollectionsBookmark
    case .Downloaded: .Download
    case .Source: .Cloud
    case .Format, .Library: .Folder
    case .Author: .Author
    case .Language, .Publisher: .Description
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
  @Environment(\.loopColors) private var colors
  let state: SmartListEditorState
  let cover: ListCover
  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      if state.draft.rules.isEmpty {
        AppSectionHeading("Matches")
      } else {
        let count = appCount(Int32(clamping: state.matches.count))
        Text("\(count) \(state.matches.count == 1 ? "match" : "matches")")
          .loopText(LoopType.section).accessibilityAddTraits(.isHeader)
      }
      if state.draft.rules.isEmpty {
        AppPanel {
          AppSettingsRow("No rules yet", supporting: "Add a rule and the books it picks show here.")
        }
      } else if state.matches.isEmpty {
        VStack(spacing: AppLayout.headingGap) {
          Text("No matching books").loopText(LoopType.section)
          Text(state.emptiedBy.map {
              "Without “\($0.first.field.label): \($0.first.phrase())”, \(appCount(Int32(clamping: $0.second))) \($0.second == 1 ? "book" : "books") would match."
            } ?? "Try changing a rule or removing a group.")
            .loopText(LoopType.sourceDescription).foregroundStyle(colors.muted)
        }.multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical, AppLayout.gridGap)
      } else {
        ScrollView(.horizontal) {
          HStack(spacing: AppLayout.gridGap) {
            ForEach(state.matchItems, id: \.self) { item in
              cover(item).aspectRatio(2 / 3, contentMode: .fit)
                .containerRelativeFrame(.horizontal, count: 2, spacing: AppLayout.gridGap)
            }
          }
        }
        if state.matches.count > state.matchItems.count {
          Text(
            "and \(appCount(Int32(clamping: state.matches.count - state.matchItems.count))) more"
          ).loopText(DesignTokens.Typography.bodyMedium)
        }
      }
    }
  }
}
