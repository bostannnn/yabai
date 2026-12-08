import Foundation
import GRDB
import Testing

@testable import CoreDatabase

struct SchemaParityTests {
  struct Export: Decodable { let database: Schema }
  struct Schema: Decodable {
    let version: Int
    let entities: [Entity]
  }
  struct Entity: Decodable {
    let tableName: String
    let createSql: String
    let fields: [Field]
    let primaryKey: PrimaryKey
    let indices: [Index]
  }
  struct Field: Decodable {
    let columnName: String
    let affinity: String
    let notNull: Bool
    let defaultValue: String?
  }
  struct PrimaryKey: Decodable { let columnNames: [String] }
  struct Index: Decodable {
    let name: String
    let unique: Bool
    let columnNames: [String]
    let orders: [String]
    let createSql: String
  }

  @Test("iOS v1 matches every statement, column, primary key and index in Room v37")
  func schemaParity() async throws {
    let url = try #require(
      Bundle.module.url(
        forResource: "room-schema-37", withExtension: "json", subdirectory: "Fixtures"))
    let schema = try JSONDecoder().decode(Export.self, from: Data(contentsOf: url)).database
    #expect(schema.version == 37)
    let expectedSQL = schema.entities.flatMap { entity in
      ([entity.createSql] + entity.indices.map(\.createSql)).map {
        $0.replacingOccurrences(of: "${TABLE_NAME}", with: entity.tableName, options: .literal)
      }
    }
    #expect(UnifiedReaderDatabase.migrationStatements == expectedSQL)
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    try await database.read { db in
      for entity in schema.entities {
        let columns = try Row.fetchAll(db, sql: "PRAGMA table_info('\(entity.tableName)')")
        #expect(columns.map { $0["name"] as String } == entity.fields.map(\.columnName))
        #expect(columns.count == entity.fields.count)
        for (column, field) in zip(columns, entity.fields) {
          #expect((column["type"] as String) == field.affinity)
          #expect((column["notnull"] as Bool) == field.notNull)
          #expect((column["dflt_value"] as String?) == field.defaultValue)
        }
        let primary = columns.filter { ($0["pk"] as Int) > 0 }.sorted {
          ($0["pk"] as Int) < ($1["pk"] as Int)
        }
        #expect(primary.map { $0["name"] as String } == entity.primaryKey.columnNames)
        let indices = try Row.fetchAll(db, sql: "PRAGMA index_list('\(entity.tableName)')")
        let explicit = indices.filter { ($0["origin"] as String) != "pk" }
        #expect(Set(explicit.map { $0["name"] as String }) == Set(entity.indices.map(\.name)))
        for expected in entity.indices {
          let index = try #require(explicit.first { ($0["name"] as String) == expected.name })
          #expect((index["unique"] as Bool) == expected.unique)
          #expect((index["partial"] as Int) == 0)
          let details = try Row.fetchAll(db, sql: "PRAGMA index_xinfo('\(expected.name)')")
            .filter { ($0["key"] as Int) == 1 }.sorted {
              ($0["seqno"] as Int) < ($1["seqno"] as Int)
            }
          #expect(details.map { $0["name"] as String } == expected.columnNames)
          let orders =
            expected.orders.isEmpty ? expected.columnNames.map { _ in "ASC" } : expected.orders
          #expect(details.map { ($0["desc"] as Bool) ? "DESC" : "ASC" } == orders)
        }
        for pkIndex in indices.filter({ ($0["origin"] as String) == "pk" }) {
          let name: String = pkIndex["name"]
          let details = try Row.fetchAll(db, sql: "PRAGMA index_xinfo('\(name)')").filter {
            ($0["key"] as Int) == 1
          }
          #expect(details.map { $0["name"] as String } == entity.primaryKey.columnNames)
          #expect(details.allSatisfy { !($0["desc"] as Bool) })
          #expect(pkIndex["unique"] as Bool)
        }
      }
      let tables = try String.fetchAll(
        db, sql: "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'")
      #expect(Set(tables) == Set(schema.entities.map(\.tableName) + ["grdb_migrations"]))
      let indices = try String.fetchAll(
        db, sql: "SELECT name FROM sqlite_master WHERE type = 'index' AND name NOT LIKE 'sqlite_%'")
      #expect(Set(indices) == Set(schema.entities.flatMap { $0.indices.map(\.name) }))
      #expect(try String.fetchAll(db, sql: "SELECT identifier FROM grdb_migrations") == ["v1"])
    }
  }
}
