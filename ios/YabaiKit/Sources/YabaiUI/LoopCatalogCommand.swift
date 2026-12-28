import SwiftUI

/// A command stays mounted while the heading, count or dynamic type changes.
public struct LoopCommandPair: Layout {
    let spread: Bool
    public init(spread: Bool = false) { self.spread = spread }

    private func frames(width: CGFloat?, subviews: Subviews) -> (rects: [CGRect], proposal: ProposedViewSize) {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified) }
        guard ideal.count == 2 else { return ([], .unspecified) }
        let gap = AppLayout.controlInset
        let needed = ideal[0].width + gap + ideal[1].width
        let available = width.flatMap { $0.isFinite ? $0 : nil } ?? needed
        if needed <= available {
            let height = max(ideal[0].height, ideal[1].height)
            let x = spread ? available - ideal[1].width : ideal[0].width + gap
            return (ideal.enumerated().map { index, size in
                CGRect(x: index == 0 ? 0 : x, y: (height - size.height) / 2, width: size.width, height: size.height)
            }, .unspecified)
        }
        let proposal = ProposedViewSize(width: available, height: nil)
        let sizes = subviews.map { $0.sizeThatFits(proposal) }
        return ([CGRect(origin: .zero, size: sizes[0]),
                CGRect(x: 0, y: sizes[0].height + gap, width: sizes[1].width, height: sizes[1].height)], proposal)
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rects = frames(width: proposal.width, subviews: subviews).rects
        let measured = rects.reduce(CGRect.null) { $0.union($1) }
        return CGSize(width: spread && proposal.width?.isFinite == true ? proposal.width ?? measured.width : measured.width,
                      height: measured.height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // Repeat the measurement proposal. A rounded ideal width can make ViewThatFits
        // choose a different, narrower heading when the child is placed.
        let layout = frames(width: bounds.width, subviews: subviews)
        for (child, frame) in zip(subviews, layout.rects) {
            child.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                        anchor: .topLeading, proposal: layout.proposal)
        }
    }
}

public struct LoopCatalogCommand: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.dynamicTypeSize) private var type
    let label: String
    let count: Int?
    let prefix: String?
    let icon: AppIcons
    let active: Bool
    let divided: Bool
    let glyph: String?
    let action: () -> Void
    @Environment(\.loopCommandsNamed) private var named

    public init(_ label: String, icon: AppIcons, count: Int? = nil, prefix: String? = nil, glyph: String? = nil,
                active: Bool = false, divided: Bool = true, action: @escaping () -> Void) {
        self.divided = divided
        self.glyph = glyph
        self.label = label
        self.count = count
        self.icon = icon
        self.prefix = prefix
        self.active = active
        self.action = action
    }

    public var body: some View {
        let filter = count != nil
        let words = named || type.isAccessibilitySize
        let accent = active || (count ?? 0) > 0
        Button(action: action) {
            HStack(spacing: 7) {
                LoopGlyph(glyph ?? (filter ? "refineY" : "sequenceY"), size: words ? 18 : 20, stroke: 1.9)
                    .foregroundStyle(colors.spot)
                if words { Text(filter ? "Filter" : prefix ?? label) }
                if let count, count > 0 { Text(String(count)).monospacedDigit() }
            }
            .loopText(LoopControlType.command)
            .foregroundStyle(accent ? colors.spot : colors.onBackground)
            .padding(.horizontal, AppLayout.controlInset).frame(minWidth: AppLayout.menuItemHeight, minHeight: 44).contentShape(Rectangle())
            .overlay(alignment: .leading) {
                // Large text puts the commands below each other.
                if divided && !type.isAccessibilitySize {
                    Rectangle().fill(colors.onBackground.opacity(0.14)).frame(width: 1, height: 16)
                }
            }
        }.buttonStyle(AppPress())
    }
}

extension EnvironmentValues {
    /// A phone shows the joined commands as icons, a tablet with their words.
    @Entry public var loopCommandsNamed = true
}

/// Remembers where a control stands on the screen. Scrolling moves it, and nobody redraws for that.
@MainActor public final class LoopPlace {
    public var frame = CGRect.zero
    public init() {}
}

/// Search among the joined commands. It says where it stands, because the field grows out of it.
public struct LoopSearchCommand: View {
    let action: (CGRect) -> Void
    @State private var place = LoopPlace()
    public init(action: @escaping (CGRect) -> Void) { self.action = action }
    public var body: some View {
        LoopCatalogCommand("Search", icon: .Search, glyph: "search", divided: false) { action(place.frame) }
            .accessibilityLabel("Search")
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [place] in place.frame = $0 }
    }
}

public struct LoopCatalogGroup<Content: View>: View {
    @Environment(\.loopColors) private var colors
    @Environment(\.dynamicTypeSize) private var type
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22)
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        layout { content }
            .background(colors.onBackground.opacity(0.07), in: shape.inset(by: 3))
            .overlay { if colors.highContrast { shape.strokeBorder(colors.muted) } }
            .accessibilityElement(children: .contain)
    }
}
