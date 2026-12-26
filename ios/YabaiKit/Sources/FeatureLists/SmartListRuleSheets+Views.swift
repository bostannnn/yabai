import CoreModel
import SwiftUI
import YabaiUI

public struct ListRulePickerSheetContent: View {
  let sections: [ListRulePickerSection]
  let onServer: SourceType?
  let onPick: (ListRuleField) -> Void
  public init(onServer: SourceType?, showShelf: Bool, onPick: @escaping (ListRuleField) -> Void) {
    self.onServer = onServer
    sections = ListRulePickerSection.sections(showShelf: showShelf)
    self.onPick = onPick
  }
  public var body: some View {
    VStack(spacing: .zero) {
      ForEach(sections) { section in
        AppSheetLabel(section.id.label)
        ForEach(section.fields, id: \.self) { field in
          AppSettingsRow(
            field.label,
            supporting: onServer != nil && field.onDeviceOnly
              ? "Lists on this device only" : field.hint,
            onClick: { onPick(field) }, enabled: !(onServer != nil && field.onDeviceOnly))
        }
        AppSheetDivider()
      }
    }
  }
}
public struct ListRuleValueSheetContent: View {
  @Environment(\.loopColors) private var colors
  let state: ListRuleValueState
  let cover: ListCover
  public init(state: ListRuleValueState, cover: @escaping ListCover = libraryListCover) {
    self.state = state
    self.cover = cover
  }
  public var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      AppSheetLabel("Condition")
      AppSegmentedRow {
        ForEach(state.operators, id: \.self) { op in
          AppSegment(op.label(state.field), selected: state.rule.operator == op) {
            state.setOperator(op)
          }
        }
      }.padding(.horizontal, AppLayout.inset)
      switch state.field.values {
      case .Names, .ReadingStatus: names
      case .Number, .Year: numbers
      case .Time: time
      case .YesNo: EmptyView()
      }
    }
  }
  private var names: some View {
    VStack(spacing: .zero) {
      if state.valueCount > SearchFromCount {
        AppSearchField(
          query: Binding(get: { state.query }, set: state.setQuery),
          placeholder: "Search \(state.valueCount) \(state.field.plural())"
        )
        .padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.headingGap)
      }
      ForEach(state.sections) { section in
        if let title = section.title { AppSheetLabel(title) }
        ForEach(section.values) { row in
          let count = row.count == 1 ? "1 book" : "\(row.count) books"
          AppSettingsRow(
            row.label, value: count, onClick: { state.toggle(row.value) },
            showChevron: false, buttonLabel: "\(row.label), \(count)",
            trailing: { AppRoundCheck(checked: row.checked) },
            leading: {
              if let item = state.sample(row.value) {
                Rectangle().fill(.clear).aspectRatio(2.0 / 3.0, contentMode: .fit)
                  .overlay { cover(item) }.frame(height: AppLayout.iconTouchSize)
                  .accessibilityHidden(true)
              }
            })
            .accessibilityValue(row.checked ? "Checked" : "Unchecked")
            .accessibilityAddTraits(row.checked ? .isSelected : [])
        }
      }
      if !state.emptyLine.isEmpty {
        Text(state.emptyLine).loopText(DesignTokens.Typography.bodyMedium)
          .foregroundStyle(colors.muted).padding(AppLayout.inset)
      }
    }
  }
  private var numbers: some View {
    VStack(spacing: AppLayout.gridGap) {
      switch state.rule.operator {
      case .Under: number(state.field.values == .Year ? "Before" : "Under", high: true)
      case .Over: number(state.field.values == .Year ? "After" : "Over", high: false)
      default:
        HStack(alignment: .bottom, spacing: AppLayout.gridGap) {
          number("From", high: false)
          number("To", high: true)
        }
      }
      Text(
        state.field.values == .Year
          ? "Years the books came out; a book with no year doesn't match."
          : "A book with no page count doesn't match."
      )
      .loopText(DesignTokens.Typography.bodyMedium)
    }.padding(.horizontal, AppLayout.inset)
  }
  private var time: some View {
    VStack(spacing: AppLayout.gridGap) {
      number("How long", high: false)
      AppSegmentedRow {
        ForEach(ListRuleTimeUnit.allCases, id: \.self) { unit in
          AppSegment(firstCharCase(unit.plural, upper: true), selected: state.rule.unit == unit) {
            state.change { $0.unit = unit }
          }
        }
      }
      if state.field == .LastRead && state.rule.operator == .NotInLast {
        Text("Books you have opened, but not for that long; a book never opened doesn't match.")
          .loopText(DesignTokens.Typography.bodyMedium)
      }
    }.padding(.horizontal, AppLayout.inset)
  }
  private func number(_ label: String, high: Bool) -> some View {
    AppTextField(
      label,
      value: Binding(
        get: { (high ? state.rule.high : state.rule.low).map(String.init) ?? "" },
        set: { state.number($0, high: high) }), numeric: true, singleLine: true)
  }
}
public struct ListRuleValueSheetFooter: View {
  let state: ListRuleValueState
  let onSave: () -> Void
  public init(state: ListRuleValueState, onSave: @escaping () -> Void) {
    self.state = state
    self.onSave = onSave
  }
  public var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      Text(state.footnote).loopText(DesignTokens.Typography.bodyMedium)
      LoopPrimaryAction("Save rule", icon: .Check, enabled: state.rule.isComplete, action: onSave)
    }
  }
}
