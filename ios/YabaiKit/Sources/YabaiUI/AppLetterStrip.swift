import SwiftUI
import CoreModel

public enum AppLetterStripDefaults {
    public static let width: CGFloat = 18
    public static let letterHeight: CGFloat = 17
    public static let letterHeightCompact: CGFloat = 15
    public static let bubbleSize: CGFloat = 60
    public static let bubbleGap: CGFloat = 12
    public static let missingAlpha = 0.38
    public static let alphabet = ["#"] + Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ").map(String.init)
    public static let minimumCount = 20
    public static func letterOf(_ name: String) -> String {
        guard let unit = trimmed(name).utf16.first, let scalar = UnicodeScalar(unit), CharacterSet.letters.contains(scalar) else { return "#" }
        let upper = String(scalar).uppercased(with: Locale(identifier: "en_US_POSIX"))
        // Kotlin uppercaseChar never expands one Char (ß stays ß).
        return upper.utf16.count == 1 ? upper : String(scalar)
    }
    public static func lettersFor(present: ModelStringSet) -> [String] {
        alphabet + present.filter { !ModelStringSet(alphabet).contains($0) }.sorted(by: textLess)
    }
    public static func letterAt(y: CGFloat, letters: [String], present: ModelStringSet, letterHeight: CGFloat = letterHeightCompact) -> String? {
        guard !letters.isEmpty, letterHeight > 0, y.isFinite else { return nil }
        let index = Int(min(CGFloat(letters.count - 1), max(0, y / letterHeight)))
        return letters.dropFirst(index).first(where: present.contains) ?? letters.prefix(index).last(where: present.contains)
    }
    // SwiftUI can accept a near miss. A drag must start inside the strip, but can then stray.
    static func acceptsStart(x: CGFloat, width: CGFloat) -> Bool {
        x >= 0 && x < width
    }
    // Place each printed mark at the slot it selects. The gesture always uses all slots.
    static func marks(count: Int, height: CGFloat) -> [Int] {
        guard count > 0, height.isFinite, height >= letterHeightCompact else { return [] }
        let capacity = Int(min(CGFloat(count), height / letterHeightCompact))
        let stride = (count + capacity - 1) / capacity
        let shown = (count + stride - 1) / stride
        return (0..<shown).map { Int((CGFloat($0) + 0.5) * CGFloat(count) / CGFloat(shown)) }
    }
    static func bubbleOffset(index: Int, letterHeight: CGFloat) -> CGSize {
        CGSize(width: -(bubbleSize + bubbleGap), height: letterHeight * CGFloat(index) - (bubbleSize - letterHeight) / 2)
    }
}
public struct AppLetterStrip: View {
    @Environment(\.loopColors) private var colors
    @GestureState private var touched: String?
    @State private var last: String?
    let letters: [String]; let present: ModelStringSet; let current: String?; let onLetter: (String) -> Void; let letterHeight: CGFloat
    public init(letters: [String] = AppLetterStripDefaults.alphabet, present: ModelStringSet, current: String?,
                letterHeight: CGFloat = AppLetterStripDefaults.letterHeightCompact, onLetter: @escaping (String) -> Void) {
        self.letters = letters; self.present = present; self.current = current; self.letterHeight = letterHeight; self.onLetter = onLetter
    }
    public var body: some View {
        let ideal = max(0, CGFloat(letters.count) * letterHeight)
        GeometryReader { proxy in
            let slot = proxy.size.height / CGFloat(max(1, letters.count))
            strip(slot, width: proxy.size.width)
        }
        .frame(minWidth: 0, idealWidth: AppLayout.minimumTouch, maxWidth: AppLayout.minimumTouch)
        .frame(idealHeight: ideal, maxHeight: ideal)
    }

    private func strip(_ slot: CGFloat, width: CGFloat) -> some View {
        AppLetterStripFace(letters: letters, present: present, current: current, touched: touched, letterHeight: slot,
                           width: min(width, AppLetterStripDefaults.width))
            .frame(width: width, alignment: .trailing)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).updating($touched) { value, state, _ in
                guard AppLetterStripDefaults.acceptsStart(x: value.startLocation.x, width: width) else { return }
                state = AppLetterStripDefaults.letterAt(y: value.location.y, letters: letters, present: present, letterHeight: slot)
            }.onChanged { value in
                guard AppLetterStripDefaults.acceptsStart(x: value.startLocation.x, width: width) else { return }
                if let letter = AppLetterStripDefaults.letterAt(y: value.location.y, letters: letters, present: present, letterHeight: slot), last.map({ !textEquals($0, letter) }) ?? true {
                    last = letter; onLetter(letter)
                }
            }.onEnded { _ in last = nil })
            .onChange(of: touched) { _, value in if value == nil { last = nil } }
            .accessibilityElement(children: .ignore).accessibilityLabel("Jump to a letter")
            .accessibilityActions { ForEach(Array(letters.filter(present.contains).enumerated()), id: \.offset) { _, letter in Button(letter) { onLetter(letter) } } }
    }
}
struct AppLetterStripFace: View {
    @Environment(\.loopColors) private var colors
    let letters: [String]; let present: ModelStringSet; let current: String?; let touched: String?; let letterHeight: CGFloat
    var width = AppLetterStripDefaults.width
    var body: some View {
        let height = CGFloat(letters.count) * letterHeight
        let marks = AppLetterStripDefaults.marks(count: letters.count, height: height)
        let step = height / CGFloat(max(1, marks.count))
        VStack(spacing: 0) {
            ForEach(marks, id: \.self) { index in
                let letter = letters[index]
                let active = current.map { textEquals($0, letter) } ?? false
                Text(letter).appTextStyle(DesignTokens.Typography.labelSmall.adjusted(size: 11, lineHeight: 12, weight: AppWeight.strong))
                    .environment(\.appTypeScale, 1)
                    .foregroundStyle(active ? colors.onAction : colors.muted)
                    .frame(width: width, height: step)
                    .background { if active { Circle().fill(colors.action) } }
                    .opacity(present.contains(letter) ? 1 : AppLetterStripDefaults.missingAlpha)
            }
        }.frame(width: width, height: height)
        .background(colors.raised, in: Capsule()).overlay(alignment: .topLeading) {
            if let touched, let index = letters.firstIndex(where: { textEquals($0, touched) }) {
                AppLetterBubble(letter: touched).offset(AppLetterStripDefaults.bubbleOffset(index: index, letterHeight: letterHeight))
            }
        }
    }
}

struct AppLetterBubble: View {
    @Environment(\.loopColors) private var colors
    let letter: String
    var body: some View {
        Text(letter).appTextStyle(DesignTokens.Typography.panelTitle.adjusted(size: 28, lineHeight: 34, weight: AppWeight.strong))
            .foregroundStyle(colors.onAction).frame(width: AppLetterStripDefaults.bubbleSize, height: AppLetterStripDefaults.bubbleSize)
            .background(colors.action, in: UnevenRoundedRectangle(topLeadingRadius: 30, bottomLeadingRadius: 30, bottomTrailingRadius: 6, topTrailingRadius: 30))
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}
