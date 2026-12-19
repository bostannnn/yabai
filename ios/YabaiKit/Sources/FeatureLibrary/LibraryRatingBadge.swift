import SwiftUI
import YabaiUI

public struct RatingBadge: View {
  let state: LibraryRatingBadgeState
  public init(state: LibraryRatingBadgeState) { self.state = state }
  public var body: some View {
    LoopCoverBadge(.rating(state.label, description: state.contentDescription))
  }
}
public typealias LibraryRatingBadge = RatingBadge
