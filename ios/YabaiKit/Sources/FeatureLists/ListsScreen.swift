import CoreModel

public struct ListsScreenActions: Sendable {
  public var onFilterChange: @MainActor @Sendable (ListsFilter) -> Void
  public var onPlaceChoiceChange: @MainActor @Sendable (ListsFilter, ListsPlaceChoice) -> Void
  public var onOpenList: @MainActor @Sendable (UserList) -> Void
  public var onContinue: @MainActor @Sendable (UserListUnderWay) -> Void
  public var onOpenBook: @MainActor @Sendable (ReadableItem) -> Void
  public var onPin: @MainActor @Sendable ([UserList], Bool) -> Void
  public var onHide: @MainActor @Sendable ([UserList], Bool) -> Void
  public var onEdit: @MainActor @Sendable (UserList) -> Void
  public var onSelectionChange: @MainActor @Sendable (ModelStringSet?) -> Void
  public var onShowWhatListsShows: @MainActor @Sendable () -> Void
  public init(
    onFilterChange: @escaping @MainActor @Sendable (ListsFilter) -> Void,
    onPlaceChoiceChange: @escaping @MainActor @Sendable (ListsFilter, ListsPlaceChoice) -> Void,
    onOpenList: @escaping @MainActor @Sendable (UserList) -> Void,
    onContinue: @escaping @MainActor @Sendable (UserListUnderWay) -> Void,
    onOpenBook: @escaping @MainActor @Sendable (ReadableItem) -> Void,
    onPin: @escaping @MainActor @Sendable ([UserList], Bool) -> Void,
    onHide: @escaping @MainActor @Sendable ([UserList], Bool) -> Void,
    onEdit: @escaping @MainActor @Sendable (UserList) -> Void,
    onSelectionChange: @escaping @MainActor @Sendable (ModelStringSet?) -> Void,
    onShowWhatListsShows: @escaping @MainActor @Sendable () -> Void
  ) {
    self.onFilterChange = onFilterChange
    self.onPlaceChoiceChange = onPlaceChoiceChange
    self.onOpenList = onOpenList
    self.onContinue = onContinue
    self.onOpenBook = onOpenBook
    self.onPin = onPin
    self.onHide = onHide
    self.onEdit = onEdit
    self.onSelectionChange = onSelectionChange
    self.onShowWhatListsShows = onShowWhatListsShows
  }
}
