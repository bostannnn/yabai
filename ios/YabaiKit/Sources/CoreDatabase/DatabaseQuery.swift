import Foundation
import GRDB

/// Keeps the Android query text intact until collection parameters are bound.
public struct DatabaseQuery: Sendable {
  public let sql: String
  public let arguments: StatementArguments

  public init(sql: String, arguments: StatementArguments = StatementArguments()) {
    self.sql = sql
    self.arguments = arguments
  }

  enum Binding: Sendable {
    case value(DatabaseValue)
    case list([DatabaseValue])
  }

  init(sql: String, bindings: [String: Binding]) {
    var expanded = sql
    var arguments: [String: DatabaseValue] = [:]
    for (name, binding) in bindings {
      switch binding {
      case .value(let value): arguments[name] = value
      case .list(let values):
        let names = values.indices.map { "\(name)_\($0)" }
        expanded = expanded.replacingOccurrences(
          of: ":\(name)", with: names.map { ":\($0)" }.joined(separator: ","), options: .literal)
        for (key, value) in zip(names, values) { arguments[key] = value }
      }
    }
    self.sql = expanded
    self.arguments = StatementArguments(arguments)
  }
}

/// Room invalidates at table granularity, including writes outside a query's WHERE clause.
/// Fetch on the writer ensures each committed state is observed; the reducer does not deduplicate.
func observeQuery<Value: Sendable>(
  database: any DatabaseWriter, tables: [String],
  fetch: @escaping @Sendable (Database) throws -> Value
) -> AsyncValueObservation<Value> {
  var observation = ValueObservation.tracking(regions: tables.map { Table($0) }, fetch: fetch)
  observation.requiresWriteAccess = true
  return observation.values(in: database)
}
