import CoreModel
import DataRepository

extension Array where Element == ReadableItem {
  func forActiveGrimmoryServer(_ session: GrimmoryStoredSession) -> [ReadableItem] {
    forSource(session.sourceType)
  }
}
