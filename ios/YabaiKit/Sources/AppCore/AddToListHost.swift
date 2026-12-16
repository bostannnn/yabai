import CoreModel
import FeatureLists
import Observation

@MainActor @Observable public final class AddToListHost {
  public var isNewListOpen: Bool
  public let sheet = AddToListState(items: [], lists: [])
  public private(set) var choices = AddToListChoices(items: [], connected: [])
  private let model: AppListsViewModel
  private let failure: ListCallback
  private var items: [ReadableItem] = []
  private var library: [ReadableItem]?
  private var lookup = ListsItemLookup([:])

  public init(model: AppListsViewModel, isNewListOpen: Bool = false, toast: @escaping ListsToast) {
    self.model = model
    self.isNewListOpen = isNewListOpen
    failure = shelfFailureToast(toast)
  }

  public func update(
    items: [ReadableItem], libraryItems: [ReadableItem], connectedSources: ModelOrderedSet<SourceType>
  ) throws {
    let next = AddToListChoices(items: items, connected: connectedSources)
    if next.server != nil && next.server != choices.server { model.refreshShelves() }
    self.items = items
    choices = next
    if library.map({ sharesCatalogStorage($0, libraryItems) }) != true {
      library = libraryItems
      lookup = ListsItemLookup(ModelStringMap(libraryItems.map { ($0.id, $0) }))
    }
    model.useCatalog(lookup)
    sheet.update(items: items, lists: model.lists,
                 serverLists: try next.lists(model.shelves ?? [], itemsById: lookup.itemsById),
                 wantToReadNote: next.wantToReadNote, itemsById: lookup.itemsById)
  }

  public func setInList(_ list: UserList, _ included: Bool) {
    model.setInList(list, items: items, inList: included, onFailure: failure)
  }

  public func create(_ name: String, _ server: NewListServer?) {
    isNewListOpen = false
    if let server { model.createServerList(server.sourceType, name: name, items: items, onFailure: failure) }
    else { model.createList(name, items: items) }
  }
}
