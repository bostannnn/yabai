import CoreModel
import FeatureLibrary
import Observation
import SwiftUI
import YabaiUI

extension UserList {
  public func checkRowLine(_ items: [ReadableItem]) -> String {
    let ordered = entries.sorted { $0.position < $1.position }
    if items.count == 1, let item = items.first,
      let index = ordered.firstIndex(where: { textEquals($0.itemId, item.id) }), isReadingOrder
    {
      return "Number \(index + 1) of \(ordered.count)"
    }
    return bookCountLabel(entries.count)
  }

  /// Name the destination on every row so it stays visible as the sheet scrolls.
  func membershipCaption(_ items: [ReadableItem], wantToReadNote: String?) -> String {
    let destination = server?.sourceType.displayName() ?? "Your lists"
    if kind == .WantToRead, let note = wantToReadNote { return "\(destination) · \(note)" }
    if items.count == 1, let item = items.first, !isReadingOrder || !contains(item.id) {
      return destination
    }
    return "\(destination) · \(checkRowLine(items))"
  }
}

@MainActor @Observable public final class AddToListState {
  public struct Row: Identifiable {
    public var id: [UInt16] { textKey(list.id) }
    public let list: UserList
    public let checked: Bool
    public let line: String
    public let covers: [ReadableItem]
  }
  public struct Section: Identifiable {
    public let id: String, title: String
    public let rows: [Row]
  }
  public private(set) var subtitle = ""
  public private(set) var sections: [Section] = []
  public init(
    items: [ReadableItem], lists: [UserList], serverLists: [UserList] = [],
    wantToReadNote: String? = nil
  ) {
    update(items: items, lists: lists, serverLists: serverLists, wantToReadNote: wantToReadNote)
  }
  public func update(
    items: [ReadableItem], lists: [UserList], serverLists: [UserList] = [],
    wantToReadNote: String? = nil, itemsById: ModelStringMap<ReadableItem> = [:]
  ) {
    subtitle =
      items.count == 1 ? items.first?.libraryBookTitle() ?? "" : bookCountLabel(items.count)
    func row(_ list: UserList) -> Row {
      Row(
        list: list, checked: !items.isEmpty && items.allSatisfy { list.contains($0.id) },
        line: list.membershipCaption(items, wantToReadNote: wantToReadNote),
        covers: list.sortedEntries().prefix(4).map { itemsById[$0.itemId] ?? $0.asReadableItem() })
    }
    let own = lists.filter { $0.isEditable && ($0.kind == .WantToRead || $0.kind == .User) }
      .sorted { ($0.kind == .WantToRead ? 0 : 1) < ($1.kind == .WantToRead ? 0 : 1) }
    var result: [Section] =
      own.isEmpty ? [] : [Section(id: "own", title: "Your lists", rows: own.map(row))]
    // The host normally supplies this filtered collection; also enforce its source contract here.
    var groups = ModelOrderedMap<ListsPair<UserListKind, SourceType>, [UserList]>()
    for list in serverLists
    where list.isEditable && (list.kind == .ServerShelf || list.kind == .ServerReadingList) {
      guard let source = list.server?.sourceType, !items.isEmpty,
        items.allSatisfy({ $0.sourceType == source })
      else { continue }
      let key = ListsPair(list.kind, source)
      groups[key, default: []].append(list)
    }
    for (key, lists) in groups {
      result.append(
        Section(
          id: "\(key.second.rawValue):\(key.first.rawValue)",
          title: key.second.displayName()
            + (key.first == .ServerShelf ? " shelves" : " reading lists"), rows: lists.map(row)))
    }
    sections = result
  }
  /// No optimistic mutation: the host publishes new lists only once its write succeeded.
  public func toggle(_ row: Row, onSetInList: (UserList, Bool) -> Void) {
    onSetInList(row.list, !row.checked)
  }
}

public struct AddToListSheetContent: View {
  @Environment(\.loopColors) private var colors
  let state: AddToListState
  public var cover: ListCover = libraryListCover
  let onSetInList: (UserList, Bool) -> Void, onNewList: () -> Void
  public init(
    state: AddToListState, onSetInList: @escaping (UserList, Bool) -> Void,
    onNewList: @escaping () -> Void, cover: @escaping ListCover = libraryListCover
  ) {
    self.cover = cover
    self.state = state
    self.onSetInList = onSetInList
    self.onNewList = onNewList
  }
  public var body: some View {
    VStack(alignment: .leading, spacing: .zero) {
      Text(state.subtitle).loopText(LoopControlType.hint)
        .foregroundStyle(colors.muted)
        .padding(.horizontal, LoopControlType.inset)
        .padding(.top, AppLayout.headingGap)
        .padding(.bottom, AppLayout.gridGap)
      ForEach(state.sections) { section in
        ForEach(section.rows) { row in
          LoopMembershipRow(
            row.list.name, supporting: row.line, checked: row.checked,
            leading: { ListJackets(items: row.covers, cover: cover).frame(width: 38) }
          ) {
            state.toggle(row, onSetInList: onSetInList)
          }
        }
      }
      AppCoverButton("New list", action: onNewList) {
        HStack(spacing: AppLayout.controlInset) {
          LoopGlyph("plus", size: 23).frame(width: 38).accessibilityHidden(true)
          Text("New list").loopText(LoopControlType.row)
        }
        .padding(.horizontal, LoopControlType.inset)
        .frame(maxWidth: .infinity, minHeight: 57, alignment: .leading)
        .foregroundStyle(colors.action)
      }
    }.padding(.bottom, AppLayout.gridGap).appDynamicType()
  }
}

public struct AddToListSheet: ViewModifier {
  @Binding var isPresented: Bool
  let state: AddToListState
  public var cover: ListCover = libraryListCover
  let onSetInList: (UserList, Bool) -> Void, onNewList: () -> Void, onDismiss: () -> Void
  let onBack: (() -> Void)?
  package var dialog: AnyView?
  public init(
    isPresented: Binding<Bool>, state: AddToListState,
    onSetInList: @escaping (UserList, Bool) -> Void, onNewList: @escaping () -> Void,
    onDismiss: @escaping () -> Void, onBack: (() -> Void)? = nil
  ) {
    _isPresented = isPresented
    self.state = state
    self.onSetInList = onSetInList
    self.onNewList = onNewList
    self.onDismiss = onDismiss
    self.onBack = onBack
  }
  public func body(content: Content) -> some View {
    content.modifier(
      AppSideSheet(
        isPresented: $isPresented, title: "Add to list",
        height: .content, onBack: onBack, onDismiss: onDismiss, loop: true
      ) {
        AddToListSheetContent(state: state, onSetInList: onSetInList, onNewList: onNewList, cover: cover)
          .background { dialog }
      } primaryAction: {
        LoopFooterButton("Done") { isPresented = false }
      })
  }
}
