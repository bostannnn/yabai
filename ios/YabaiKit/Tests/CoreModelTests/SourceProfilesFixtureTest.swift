import Testing
@testable import CoreModel

extension SourceCapability: FixtureEnum {}
extension SourceListKind: FixtureEnum {}

struct SourceProfilesFixtureTest {
  @Test func kotlinFixtures() throws {
    try runFixtures("SourceProfiles", handlers: [
      "SourceType.profile": { input in
        let profile = try input.value("sourceType", SourceType.self).profile
        return .object([
          ("displayName", profile.displayName.fixtureJSON),
          ("startChoiceLine", profile.startChoiceLine.fixtureJSON),
          ("defaultServerUrl", profile.defaultServerUrl.fixtureJSON),
          ("defaultBackupServerUrl", profile.defaultBackupServerUrl.fixtureJSON),
          ("capabilities", SourceCapability.allCases.filter { profile.capabilities.contains($0) }.fixtureJSON),
          ("remoteStreamFormats", FormatType.allCases.filter { profile.remoteStreamFormats.contains($0) }.fixtureJSON),
          ("downloadFormats", FormatType.allCases.filter { profile.downloadFormats.contains($0) }.fixtureJSON),
          ("supportsManualReadStatus", profile.supportsManualReadStatus.fixtureJSON),
          ("epubHasPrintedPageCount", profile.epubHasPrintedPageCount.fixtureJSON),
          ("filterPanels", profile.filterPanels.fixtureJSON),
          ("localJournalWriteSyncState", profile.localJournalWriteSyncState.fixtureJSON),
          ("remoteReadingSessionSyncState", profile.remoteReadingSessionSyncState.fixtureJSON),
          ("libraryGridPagesFromDatabase", profile.libraryGridPagesFromDatabase.fixtureJSON),
          ("libraryRecomputeOffMain", profile.libraryRecomputeOffMain.fixtureJSON),
          ("libraryShelvesFromDatabase", profile.libraryShelvesFromDatabase.fixtureJSON),
          ("newListKind", profile.newListKind.fixtureJSON),
          ("sharedListsTitle", profile.sharedListsTitle.fixtureJSON),
          ("sharedListsUsePromotedCount", profile.sharedListsUsePromotedCount.fixtureJSON),
          ("emptyListsTitle", profile.emptyListsTitle.fixtureJSON),
          ("seriesGrouping", profile.seriesGrouping.map { grouping in
            .object([
              ("containerIdPrefix", grouping.containerIdPrefix.fixtureJSON),
              ("usesRemoteFileId", grouping.usesRemoteFileId.fixtureJSON),
              ("includesLocations", grouping.includesLocations.fixtureJSON),
            ])
          } ?? .null),
          ("showsSettingsFastSyncAction", profile.showsSettingsFastSyncAction.fixtureJSON),
          ("serverAssetPathFragments", profile.serverAssetPathFragments.fixtureJSON),
          ("serverAssetPathPattern", profile.serverAssetPathPattern.fixtureJSON),
        ])
      },
      "AllLibraryFilterPanels": { _ in AllLibraryFilterPanels.fixtureJSON },
    ])
  }
}
