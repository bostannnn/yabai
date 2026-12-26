/// A view is encoded entirely in the existing filters.
public enum LibraryView: Hashable, Sendable {
  case All, InProgress, NotStarted, OnThisDevice, Library(String)

  public static func == (lhs: Self, rhs: Self) -> Bool {
    switch (lhs, rhs) {
    case (.All, .All), (.InProgress, .InProgress), (.NotStarted, .NotStarted),
         (.OnThisDevice, .OnThisDevice): true
    case let (.Library(a), .Library(b)): textKey(a) == textKey(b)
    default: false
    }
  }

  public func hash(into hasher: inout Hasher) {
    switch self {
    case .All: hasher.combine(0)
    case .InProgress: hasher.combine(1)
    case .NotStarted: hasher.combine(2)
    case .OnThisDevice: hasher.combine(3)
    case .Library(let id):
      hasher.combine(4)
      hasher.combine(textKey(id))
    }
  }

  public var filterPanel: LibraryFilterPanel? {
    switch self {
    case .All: nil
    case .InProgress, .NotStarted: .ReadingStatus
    case .OnThisDevice: .Location
    case .Library: .Library
    }
  }
}

private extension SourceType {
  var offersOnThisDevice: Bool { !profile.downloadFormats.isEmpty }
  var offersLibraryViews: Bool { profile.capabilities.contains(.LIBRARY_LIST) }
}

public func libraryViews(_ source: SourceType, libraryIds: [String] = []) -> [LibraryView] {
  var result: [LibraryView] = [.All, .InProgress, .NotStarted]
  if source.offersOnThisDevice { result.append(.OnThisDevice) }
  if source.offersLibraryViews && libraryIds.count > 1 {
    result += libraryIds.map(LibraryView.Library)
  }
  return result
}

public extension LibraryFilterState {
  func libraryView(_ source: SourceType) -> LibraryView {
    if readingStatuses == [.IN_PROGRESS] { return .InProgress }
    if readingStatuses == [.NOT_STARTED] { return .NotStarted }
    if source.offersOnThisDevice && fileLocations == [.LOCAL] { return .OnThisDevice }
    if source.offersLibraryViews, libraries.count == 1, let id = Array(libraries).first {
      return .Library(id)
    }
    return .All
  }

  func besides(_ view: LibraryView) -> Self {
    guard let panel = view.filterPanel else { return self }
    return visibleInPanels(LibraryFilterPanel.allCases.filter { $0 != panel })
  }

  func withView(_ view: LibraryView, source: SourceType) -> Self {
    var current = libraryView(source)
    guard current != view else { return self }
    var result = self
    // Remove secondary picks that would otherwise become the new heading.
    while current != .All {
      result = result.besides(current)
      current = result.libraryView(source)
    }
    switch view {
    case .All: break
    case .InProgress: result.readingStatuses = [.IN_PROGRESS]
    case .NotStarted: result.readingStatuses = [.NOT_STARTED]
    case .OnThisDevice: result.fileLocations = [.LOCAL]
    case .Library(let id): result.libraries = [id]
    }
    return result
  }
}

public func countLibraryViews(
  items: [ReadableItem], downloadedRemoteItemIds: ModelStringSet,
  readingStatusProvider: (ReadableItem) -> LibraryReadingStatus?
) -> ModelOrderedMap<LibraryView, Int> {
  var inProgress = 0
  var notStarted = 0
  var onDevice = 0
  var libraries = ModelStringMap<Int>()
  for item in items {
    libraries[item.libraryId, default: 0] += 1
    switch readingStatusProvider(item) {
    case .IN_PROGRESS: inProgress += 1
    case .NOT_STARTED: notStarted += 1
    default: break
    }
    if item.fileLocation(downloadedRemoteItemIds) == .LOCAL { onDevice += 1 }
  }
  var result: ModelOrderedMap<LibraryView, Int> = [
    .All: items.count, .InProgress: inProgress, .NotStarted: notStarted, .OnThisDevice: onDevice
  ]
  for id in libraries.keys.sorted(by: textLess) { result[.Library(id)] = libraries[id] }
  return result
}
