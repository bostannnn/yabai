import CoreModel

public enum SourceStartMode: Hashable, Sendable {
  case firstLaunch, addSource
}

extension SourceType {
  internal func startChoiceLine() -> String {
    switch self {
    case .KAVITA: "Manga, comics and books from a Kavita server"
    case .STUMP: "Comics, manga and books from a Stump server"
    case .GRIMMORY: "Books from a Grimmory server"
    case .LOCAL: "Import EPUB, PDF, CBZ or CBR files"
    }
  }
}
