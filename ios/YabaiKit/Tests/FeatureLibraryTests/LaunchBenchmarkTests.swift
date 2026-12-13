import CoreModel
import Foundation
import Testing
@testable import FeatureLibrary

// Run with YABAI_BENCHMARKS=1 scripts/kit-test.sh --disable-automatic-resolution --filter LaunchBenchmarkTests --no-parallel
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["YABAI_BENCHMARKS"] == "1"))
struct LaunchBenchmarkTests {
  private func measure(_ name: String, cpuLimit: Duration, run: () throws -> LaunchSample) throws {
    let samples = try (0..<3).map { _ in try run() }
    LaunchSample.check(name, samples, cpuLimit: cpuLimit)
  }

  @Test("LibrarySourceIndex.build benchmark") func indexBenchmark() throws {
    let catalog = try LaunchCatalog()
    try measure("LibrarySourceIndex.build", cpuLimit: .seconds(6)) {
      let timer = LaunchTimer()
      let index = try LibrarySourceIndex.build(libraries: catalog.libraries, items: catalog.items)
      let elapsed = timer.stop()
      #expect(index.rawSourceItems(.KAVITA).count == 17_000)
      #expect(index.issueGroupsFor(.KAVITA).count == 1_000)
      #expect(index.rawSourceItems(.GRIMMORY).count == 3_000)
      return elapsed
    }
  }

  @Test("computeQuick cold and warm benchmark") func quickBenchmark() throws {
    let catalog = try LaunchCatalog()
    let input = LibraryDerivedStateInput(
      selectedSource: .GRIMMORY, libraries: catalog.libraries, items: catalog.items,
      progressByItemId: catalog.progress)
    func quick(_ computer: LibraryDerivedStateComputer) throws -> LaunchSample {
      let timer = LaunchTimer()
      let result = try computer.computeQuick(input)
      let elapsed = timer.stop()
      #expect(result.visibleItems.count == 3_000)
      return elapsed
    }
    try measure("computeQuick cold", cpuLimit: .seconds(12)) {
      try quick(LibraryDerivedStateComputer())
    }
    let warm = LibraryDerivedStateComputer()
    _ = try quick(warm)
    try measure("computeQuick warm", cpuLimit: .seconds(6)) { try quick(warm) }
  }
}
