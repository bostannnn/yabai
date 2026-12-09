import CoreModel
import DataRepository
import FeatureSettings

/// The account a sign-in or sync request is for: the key of its cached library list.
public protocol SourceSyncRequest: Sendable {
  var baseUrl: String { get }
  var username: String { get }
}

public struct SourceSyncProgress: Hashable, Sendable {
  public var message: String
  public var fraction: Float?

  public init(message: String, fraction: Float?) {
    self.message = message
    self.fraction = fraction
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textEquals(lhs.message, rhs.message)
      && lhs.fraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern }
        == rhs.fraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern }
  }

  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(message))
    hasher.combine(fraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern })
  }
}

public enum SourceSyncPreparation<Request, Session: StoredSourceSession> {
  case invalid(connection: RemoteSourceConnectionUiState)
  case missingSession
  case ready(
    request: Request, activeConnection: RemoteSourceConnectionUiState, fallbackSession: Session?,
    successConnectionMessage: String, failurePrefix: String)
}

extension SourceSyncPreparation: Sendable where Request: Sendable {}
extension SourceSyncPreparation: Equatable where Request: Equatable {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    switch (lhs, rhs) {
    case (.invalid(let a), .invalid(let b)): return a == b
    case (.missingSession, .missingSession): return true
    case (
      .ready(let ar, let ac, let asession, let am, let af),
      .ready(let br, let bc, let bsession, let bm, let bf)
    ):
      return ar == br && ac == bc && asession == bsession && textEquals(am, bm)
        && textEquals(af, bf)
    default: return false
    }
  }
}

public enum SourceSyncExecutionResult: Equatable, Sendable {
  case success(
    libraryCount: Int, itemCount: Int, supportedFormatCounts: ModelOrderedMap<FormatType, Int>,
    availableLibraries: [Library] = [], hasCatalogChanges: Bool = true,
    connection: RemoteSourceConnectionUiState)
  case failure(message: String, connection: RemoteSourceConnectionUiState)

  public static func == (lhs: Self, rhs: Self) -> Bool {
    switch (lhs, rhs) {
    case (
      .success(let al, let ai, let af, let aa, let ah, let ac),
      .success(let bl, let bi, let bf, let ba, let bh, let bc)
    ):
      return al == bl && ai == bi && af == bf && aa == ba && ah == bh && ac == bc
    case (.failure(let am, let ac), .failure(let bm, let bc)): return textEquals(am, bm) && ac == bc
    default: return false
    }
  }
}

public enum SourceConnectExecutionResult: Equatable, Sendable {
  case success(
    libraryCount: Int, availableLibraries: [Library] = [], connection: RemoteSourceConnectionUiState
  )
  case failure(message: String, connection: RemoteSourceConnectionUiState)

  public static func == (lhs: Self, rhs: Self) -> Bool {
    switch (lhs, rhs) {
    case (.success(let al, let aa, let ac), .success(let bl, let ba, let bc)):
      return al == bl && aa == ba && ac == bc
    case (.failure(let am, let ac), .failure(let bm, let bc)): return textEquals(am, bm) && ac == bc
    default: return false
    }
  }
}
