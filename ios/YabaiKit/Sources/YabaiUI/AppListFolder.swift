import SwiftUI

public enum AppListFolderMark: String, Sendable {
    case pinned = "Pinned"
    case updatesItself = "Updates itself"
    var icon: AppIcons { self == .pinned ? .Keep : .Tune }
}

public struct AppListFolderWords: Sendable {
    public let name, line: String
    public let marks: [AppListFolderMark]
    public init(name: String, line: String, marks: [AppListFolderMark] = []) {
        self.name = name
        self.line = line
        self.marks = marks
    }
    public var value: String { ([line] + marks.map(\.rawValue)).joined(separator: ", ") }
}

public enum AppListFolderDefaults {
    public static let covers = 3
    public static let edge: CGFloat = 8
    public static let shape = RoundedRectangle(cornerRadius: 26)
    public static let gap = AppLayout.inset
    public static let narrowest: CGFloat = 300
    public static let landscapeHeight: CGFloat = 480
    static let nameTop: CGFloat = 19
    static let lineGap: CGFloat = 6
    static let markGap: CGFloat = 5
    static let markSize: CGFloat = 14
    static let fanEnd: CGFloat = 18
    static let fanTop: CGFloat = 20
    static let fanStep = CGSize(width: 24, height: 9)
    static let fanLift: CGFloat = 7
    static let coverAspect: CGFloat = 1.5
    static let castInset: CGFloat = 10
    static let castRadius: CGFloat = 11 // Half of the design's blur of 22.
    static let castOffset: CGFloat = -10
    static let cast = Color.black.opacity(0.55)
    static let rim = LinearGradient(stops: [
        .init(color: .white.opacity(0.29), location: 0),
        .init(color: .white.opacity(0.11), location: 0.12),
        .init(color: .white.opacity(0.11), location: 1)
    ], startPoint: .top, endPoint: .bottom)
    static let line = AppTextStyle(size: 13, lineHeight: 17, weight: 640, letterSpacingEm: 0, family: .sans, group: "Loop")
    public static func shade(_ index: Int) -> Double { Double(index) * 0.14 }

    public static func phone(textScale: CGFloat = 1, accessibility: Bool = false) -> AppListFolderSize {
        .init(height: 196, pitch: 112, cover: 76, title: 22, scale: textScale, overlaps: !accessibility)
    }

    public static func tablet(textScale: CGFloat = 1, accessibility: Bool = false) -> AppListFolderSize {
        .init(height: 236, pitch: 132, cover: 80, title: 20, scale: textScale, overlaps: !accessibility)
    }
}

public struct AppListFolderSize: Equatable, Sendable {
    private typealias D = AppListFolderDefaults
    public let height, pitch, cover: CGFloat
    public let overlaps: Bool
    let nameStyle: AppTextStyle
    private let scale: CGFloat
    public var nameLines: Int? { overlaps ? 2 : nil }
    public var overhang: CGFloat { height - pitch }
    var fanWidth: CGFloat { D.fanEnd + cover + D.fanStep.width * CGFloat(D.covers - 1) }
    var fanHeight: CGFloat { cover * D.coverAspect + D.fanStep.height * CGFloat(D.covers - 1) }
    fileprivate init(height: CGFloat, pitch: CGFloat, cover: CGFloat, title: CGFloat, scale: CGFloat, overlaps: Bool) {
        let more = 64 * min(1, max(0, scale - 1))
        self.height = height + more
        self.pitch = pitch + more
        self.cover = cover
        self.scale = scale
        self.overlaps = overlaps
        nameStyle = .init(size: title, lineHeight: title * 1.1, weight: 800, letterSpacingEm: -0.05, family: .sans, group: "Loop")
    }

    public func cover(_ index: Int, width: CGFloat) -> CGRect {
        CGRect(x: width - D.fanEnd - cover - CGFloat(index) * D.fanStep.width,
               y: D.fanTop + CGFloat(index) * D.fanStep.height, width: cover, height: cover * D.coverAspect)
    }

    public func name(width: CGFloat) -> CGRect {
        let end = overlaps ? fanWidth + AppLayout.headingGap : AppLayout.inset
        return CGRect(x: AppLayout.inset, y: D.nameTop, width: max(0, width - AppLayout.inset - end),
                      height: nameStyle.lineHeight * scale * CGFloat(nameLines ?? 1))
    }
}

private struct FolderLift: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.environment(\.folderLifted, configuration.isPressed && !reduceMotion)
    }
}

private extension EnvironmentValues {
    @Entry var folderLifted = false
}

public struct AppListFolder<Cover: View>: View {
    private typealias D = AppListFolderDefaults
    @Environment(\.loopColors) private var colors
    private let words: AppListFolderWords
    private let tones: LoopCoverTones?
    private let covers: Int
    private let size: AppListFolderSize
    private let onClick: () -> Void
    private let cover: (Int) -> Cover

    public init(words: AppListFolderWords, tones: LoopCoverTones?, covers: Int,
                size: AppListFolderSize = AppListFolderDefaults.phone(), onClick: @escaping () -> Void,
                @ViewBuilder cover: @escaping (Int) -> Cover) {
        self.words = words
        self.tones = tones
        self.covers = tones == nil ? 0 : min(D.covers, max(0, covers))
        self.size = size
        self.onClick = onClick
        self.cover = cover
    }

    public var body: some View {
        Button(action: onClick) {
            VStack(alignment: .trailing, spacing: .zero) {
                labels
                if !size.overlaps { fan.padding(.bottom, AppLayout.inset) }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: size.overlaps ? size.height : nil, alignment: .topLeading)
            .overlay(alignment: .topTrailing) { if size.overlaps { fan } }
            .background { if let tones { LoopCoverField(tones: tones) } else { colors.raised } }
            .clipShape(D.shape)
            .overlay {
                if colors.highContrast || tones == nil {
                    D.shape.strokeBorder(colors.highContrast ? colors.onBackground : colors.hair, lineWidth: AppLayout.hairline)
                } else {
                    D.shape.strokeBorder(D.rim, lineWidth: AppLayout.hairline)
                }
            }
            .background {
                if !colors.highContrast {
                    D.shape.inset(by: D.castInset).fill(colors.raised)
                        .shadow(color: D.cast, radius: D.castRadius, y: D.castOffset)
                }
            }
            .contentShape(D.shape)
        }
        .buttonStyle(FolderLift())
        .accessibilityLabel(words.name)
        .accessibilityValue(words.value)
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: D.lineGap) {
            Text(words.name).loopText(size.nameStyle).lineLimit(size.nameLines)
                .foregroundStyle(tones == nil ? colors.onBackground : colors.coverInk)
            HStack(spacing: D.markGap) {
                ForEach(words.marks, id: \.self) { mark in AppIcon(mark.icon, size: D.markSize) }
                Text(words.line).loopText(D.line).lineLimit(1)
            }.foregroundStyle(tones == nil ? colors.muted : colors.coverSecondInk)
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, AppLayout.inset).padding(.top, D.nameTop)
        .padding(.trailing, size.overlaps ? size.fanWidth + AppLayout.headingGap : AppLayout.inset)
    }

    private var fan: some View {
        ZStack(alignment: .topLeading) {
            ForEach((0..<(covers == 0 ? D.covers : covers)).reversed(), id: \.self) { index in
                let rect = size.cover(index, width: size.fanWidth)
                Group {
                    if covers == 0 {
                        AppCoverShape().fill(colors.raised)
                            .overlay(AppCoverShape().stroke(colors.hair, lineWidth: AppLayout.hairline))
                    } else {
                        cover(index).overlay {
                            if !colors.highContrast { AppCoverShape().fill(.black.opacity(D.shade(index))) }
                        }
                    }
                }
                .frame(width: rect.width, height: rect.height)
                .offset(x: rect.minX, y: rect.minY)
            }
        }
        .frame(width: size.fanWidth, height: D.fanTop + size.fanHeight, alignment: .topLeading)
        .modifier(FanPress()).accessibilityHidden(true)
    }
}

private struct FanPress: ViewModifier {
    @Environment(\.folderLifted) private var lifted
    func body(content: Content) -> some View {
        content.offset(y: lifted ? -AppListFolderDefaults.fanLift : 0).animation(AppMotion.spatialFast, value: lifted)
    }
}
