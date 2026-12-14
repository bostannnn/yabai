import AppCore
import CoreModel
import FeatureLibrary
import FeatureSettings
import Testing

struct AppLibraryRefreshStateTest {
  @Test("refresh library shows on every connected server and not on local")
  func refreshLibraryShowsOnEveryConnectedServerAndNotOnLocal() {
    var state = AppUiState(connections: [
      .KAVITA: .init(source: .KAVITA, hasStoredSession: true),
      .GRIMMORY: .init(source: .GRIMMORY, hasStoredSession: true),
    ])
    for source in [SourceType.KAVITA, .GRIMMORY] {
      state.selectedSource = source
      #expect(
        state.libraryRefreshTopBarState()
          == LibraryRefreshTopBarState(isVisible: true, isEnabled: true, isRefreshing: false))
    }
    state.selectedSource = .LOCAL
    #expect(state.libraryRefreshTopBarState() == LibraryRefreshTopBarState())
    #expect(
      AppUiState(selectedSource: .GRIMMORY).libraryRefreshTopBarState()
        == LibraryRefreshTopBarState())
  }
  @Test("the ring shows while any sync of the library runs, not while it connects")
  func theRingShowsWhileAnySyncOfTheLibraryRunsNotWhileItConnects() {
    func doing(_ action: ServerConnectionAction) -> LibraryRefreshTopBarState {
      AppUiState(selectedSource: .GRIMMORY).withConnection(
        .GRIMMORY,
        .init(source: .GRIMMORY, hasStoredSession: true, isConnecting: true, activeAction: action)
      ).libraryRefreshTopBarState()
    }
    for action in [ServerConnectionAction.fastSync, .sync, .fullSync] {
      #expect(
        doing(action)
          == LibraryRefreshTopBarState(isVisible: true, isEnabled: false, isRefreshing: true))
    }
    #expect(
      doing(.connect)
        == LibraryRefreshTopBarState(isVisible: true, isEnabled: false, isRefreshing: false))
  }
}
