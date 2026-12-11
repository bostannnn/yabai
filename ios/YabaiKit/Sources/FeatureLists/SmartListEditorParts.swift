import CoreModel

public let PhraseValueLimit = 4
public let MatchRows = 3
public let MatchStripCount = 12
extension ListRule {
  public func phrase() -> String {
    let shown = values.map { field.valueLabel($0) }
    func joined(_ word: String) -> String {
      if shown.count <= 1 { return shown.first ?? "" }
      if shown.count > PhraseValueLimit {
        return shown.prefix(PhraseValueLimit - 1).joined(separator: ", ")
          + " \(word) \(shown.count-PhraseValueLimit+1) more"
      }
      return shown.dropLast().joined(separator: ", ") + " \(word) " + (shown.last ?? "")
    }
    let pages = field == .Pages ? " pages" : ""
    let year = field.values == .Year
    switch `operator` {
    case .AnyOf: return joined("or")
    case .AllOf: return joined("and")
    case .NoneOf: return "Not \(joined("or"))"
    case .Under:
      return year
        ? "Before \(high.map(String.init) ?? "")" : "Under \(high.map(String.init) ?? "")\(pages)"
    case .Over:
      return year
        ? "After \(low.map(String.init) ?? "")" : "Over \(low.map(String.init) ?? "")\(pages)"
    case .Between: return "\(low.map(String.init) ?? "")–\(high.map(String.init) ?? "")\(pages)"
    case .Is: return "Yes"
    case .IsNot: return "No"
    default: return firstCharCase(summary(), upper: true)
    }
  }
}
