// Port of SourceConnectivityState.kt. Keep behavior aligned with Android.
import Foundation

public enum SourceConnectivityState: String, CaseIterable, Sendable, Hashable {
  case Unknown, Checking, Online, Offline
}
