import SwiftUI
import YabaiUI

public struct LibraryCoverProgressBar: View {
  let fraction: Float
  public init(fraction: Float) { self.fraction = fraction }
  public var body: some View { AppCoverProgress(fraction: fraction) }
}
