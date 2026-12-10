import FeatureReaderCore
import SwiftUI
import YabaiUI
struct EpubPageNumbers: View {
    let numbers: [ReaderPageNumber]; let color: AppRGBA; let height: CGFloat; let sideInset: CGFloat
    var body: some View {
        ReaderPageNumbers(numbers: numbers, style: .OnPaper(color: ReaderColor(color)))
            .padding(.horizontal, sideInset).frame(height: height).accessibilityIdentifier(EpubPageNumbersTag)
    }
}
