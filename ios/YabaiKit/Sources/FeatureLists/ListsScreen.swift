import CoreModel

public struct ListsScreenActions: Sendable {
  public var onFilterChange: @Sendable (ListsFilter) -> Void
  public var onPlaceChoiceChange: @Sendable (ListsFilter, ListsPlaceChoice) -> Void
  public var onOpenList: @Sendable (UserList) -> Void
  public var onContinue: @Sendable (UserListUnderWay) -> Void
  public var onOpenBook: @Sendable (ReadableItem) -> Void
  public var onPin: @Sendable ([UserList], Bool) -> Void
  public var onHide: @Sendable ([UserList], Bool) -> Void
  public var onEdit: @Sendable (UserList) -> Void
  public var onSelectionChange: @Sendable (ModelStringSet?) -> Void
  public var onShowWhatListsShows: @Sendable () -> Void
  public init(
    onFilterChange: @escaping @Sendable (ListsFilter) -> Void,
    onPlaceChoiceChange: @escaping @Sendable (ListsFilter, ListsPlaceChoice) -> Void,
    onOpenList: @escaping @Sendable (UserList) -> Void,
    onContinue: @escaping @Sendable (UserListUnderWay) -> Void,
    onOpenBook: @escaping @Sendable (ReadableItem) -> Void,
    onPin: @escaping @Sendable ([UserList], Bool) -> Void,
    onHide: @escaping @Sendable ([UserList], Bool) -> Void,
    onEdit: @escaping @Sendable (UserList) -> Void,
    onSelectionChange: @escaping @Sendable (ModelStringSet?) -> Void,
    onShowWhatListsShows: @escaping @Sendable () -> Void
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
