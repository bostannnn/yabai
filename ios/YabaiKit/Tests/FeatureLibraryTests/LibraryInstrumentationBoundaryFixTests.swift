import Foundation
import Testing

struct LibraryInstrumentationBoundaryFixTests {
  @Test func fix_instrumentation_ports_exercise_screen_boundaries() throws {
    // This finding concerns weakened tests, not a demonstrated production failure. Guard the
    // four ports' boundary as well as running their behavioral assertions on the mounted screen.
    let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appendingPathComponent("LibraryScreenInstrumentationTests.swift")
    let source = try String(contentsOf: file, encoding: .utf8)
    #expect(source.contains("slots.topContent ="))
    #expect(source.contains("ScreenTestMount("))
    #expect(!source.contains("content: LoadingLibraryState("))
    let prefetchCases = source.components(separatedBy: "struct LibraryCoverPrefetchSmokeTest").last ?? ""
    #expect(!prefetchCases.contains("try await state.run("))
    let screenFile = file.deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent("Sources/FeatureLibrary/LibraryScreen.swift")
    let screen = try String(contentsOf: screenFile, encoding: .utf8)
    #expect(screen.contains("emptyGridContent(columns: columns)"))
  }
}
