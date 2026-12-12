import CoreModel
import DataKavita
import DataRepository

// The repository's public fetch helper bounds its throwing task group and flattens in input
// order. One result per request gives the same ordering for metadata and progress as awaitAll.
func fetchKavitaInOrder<Input: Sendable, Output: Sendable>(
  _ inputs: [Input], concurrency: Int,
  request: @escaping @Sendable (Input) async throws -> Output
) async throws -> [Output] {
  try await fetchSeriesEntriesWithProgress(
    sourceLabel: "Kavita", series: inputs, onProgress: { _, _ in },
    detailRequestConcurrency: concurrency
  ) { [try await request($0)] }
}

func withKavitaSeriesMetadata(
  api: any KavitaApi, tokens: KavitaRunTokens, series: [KavitaSeriesEntry]
) async throws -> [KavitaSeriesEntry] {
  try await fetchKavitaInOrder(series, concurrency: 6) { entry in
    let result = try await runSuspendCatching {
      try await tokens.run { token, _ in
        try await api.getSeriesMetadata(accessToken: token, seriesId: entry.id)
      }
    }
    switch result {
    case .success(let metadata):
      return metadata.map(entry.withMetadata) ?? entry
    case .failure(let error):
      try Task.checkCancellation()
      if error is KavitaUnauthorizedException { throw error }
      return entry
    }
  }
}
