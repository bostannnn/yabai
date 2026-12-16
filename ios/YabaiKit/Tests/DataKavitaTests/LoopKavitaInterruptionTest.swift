import DataKavita
import Foundation
import Testing

/// Only the disposable loopback account supplied by the acceptance runner.
struct LoopKavitaInterruptionTest {
  private struct Login: Decodable {
    let username: String
    let password: String
  }

  @Test(.enabled(if: ProcessInfo.processInfo.environment["YABAI_KAVITA_QA_PORT"] != nil))
  func retryInterruptedChapter() async throws {
    let env = ProcessInfo.processInfo.environment
    let port = try #require(env["YABAI_KAVITA_QA_PORT"].flatMap(UInt16.init))
    let chapter = try #require(env["YABAI_KAVITA_QA_CHAPTER"].flatMap(Int.init))
    let auth = try #require(env["YABAI_KAVITA_QA_AUTH"])
    let path = try #require(env["YABAI_KAVITA_QA_BOOK"])
    let expected = try Data(contentsOf: URL(fileURLWithPath: path))
    let login = try JSONDecoder().decode(Login.self, from: Data(contentsOf: URL(fileURLWithPath: auth)))
    let client = URLSession(configuration: .ephemeral)
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer {
      client.invalidateAndCancel()
      try? FileManager.default.removeItem(at: file)
    }
    let api = KtorKavitaApi(httpClient: client, baseUrl: "http://127.0.0.1:\(port)")
    let session = try await api.login(username: login.username, password: login.password)
    func fetch() async throws {
      try await api.downloadChapter(accessToken: session.accessToken, chapterId: String(chapter),
                                    apiKey: session.apiKey, destination: file)
    }
    do {
      try await fetch()
      Issue.record("Accepted a truncated chapter")
    } catch is URLError {}
    let partial = try Data(contentsOf: file)
    #expect(!partial.isEmpty && partial.count < expected.count)
    #expect(expected.starts(with: partial))
    try await fetch()
    let actual = try Data(contentsOf: file)
    #expect(actual == expected)
  }
}
