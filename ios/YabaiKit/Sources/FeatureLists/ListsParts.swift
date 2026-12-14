public enum ListsFold: String, Hashable, Sendable { case Finished, Hidden }
public func namesLine(_ lists: [UserList]) -> String {
  let names = lists.prefix(3).map(\.name).joined(separator: ", ")
  return lists.count > 3 ? "\(names) and \(lists.count-3) more" : names
}
