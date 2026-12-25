import SwiftUI
import CoreModel

public enum AppLetterGridDefaults {
    public static let keyHeight = AppLayout.minimumTouch
    public static let gap: CGFloat = 4
    public static let emptyAlpha = 0.35
    public static let latin = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ").map(String.init)
    public static let cyrillic = Array("АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЭЮЯ").map(String.init)
}
public struct AppLetterGrid: View {
    @Environment(\.appTheme) private var theme
    let alphabets: [[String]]; let available: ModelStringSet; let onLetter: (String) -> Void; let letterLabel: (String) -> String
    public init(alphabets: [[String]], available: ModelStringSet, onLetter: @escaping (String) -> Void, letterLabel: @escaping (String) -> String = { "Open at \($0)" }) {
        self.alphabets = alphabets; self.available = available; self.onLetter = onLetter; self.letterLabel = letterLabel
    }
    public var body: some View {
        let shown = alphabets.filter { $0.contains(where: available.contains) }
        VStack(spacing: AppLetterGridDefaults.gap) {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, letters in
                let gap = AppLetterGridDefaults.gap
                LazyVGrid(columns: [GridItem(.adaptive(minimum: AppLayout.minimumTouch), spacing: gap)], spacing: gap) {
                    ForEach(letters, id: \.self) { letter in key(letter) }
                }
            }
        }
    }
    private func key(_ letter: String) -> some View {
        Button { onLetter(letter) } label: {
            Text(letter).appTextStyle(DesignTokens.Typography.button.adjusted(size: 13, weight: AppWeight.caption))
                .frame(maxWidth: .infinity).frame(height: AppLetterGridDefaults.keyHeight)
                .background(theme.colors[.surfaceContainerLow].color, in: RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusInner))
        }.buttonStyle(.plain).disabled(!available.contains(letter)).opacity(available.contains(letter) ? 1 : AppLetterGridDefaults.emptyAlpha).accessibilityLabel(letterLabel(letter))
    }
}
