import SwiftUI

public struct ReorderItemBounds: Equatable, Hashable, Sendable {
    public let top: CGFloat; public let height: CGFloat
    public var center: CGFloat { top + height / 2 }
    public init(top: CGFloat, height: CGFloat) { self.top = top; self.height = height }
}
public func resolveReorderTarget(index: Int, draggedCenter: CGFloat, boundsByIndex: [Int: ReorderItemBounds]) -> Int {
    if let above = boundsByIndex[index - 1], draggedCenter < above.center { return index - 1 }
    if let below = boundsByIndex[index + 1], draggedCenter > below.center { return index + 1 }
    return index
}
public extension Array {
    func movedItem(fromIndex: Int, toIndex: Int) -> Self {
        guard fromIndex != toIndex, indices.contains(fromIndex), indices.contains(toIndex) else { return self }
        var copy = self; copy.insert(copy.remove(at: fromIndex), at: toIndex); return copy
    }
}
@MainActor @Observable public final class AppReorderState {
    public private(set) var draggingIndex: Int?
    public private(set) var dragOffset: CGFloat = 0
    @ObservationIgnored private var boundsByIndex: [Int: ReorderItemBounds] = [:]
    @ObservationIgnored public var onMove: (Int, Int) -> Void
    /// Use the same state on a parent `.appReorderContainer` and every stable-ID child.
    let coordinateSpace = UUID()
    public init(onMove: @escaping (Int, Int) -> Void) { self.onMove = onMove }
    public func updateBounds(index: Int, top: CGFloat, height: CGFloat) {
        if index != draggingIndex { boundsByIndex[index] = ReorderItemBounds(top: top, height: height) }
    }
    public func onDragStart(index: Int) { draggingIndex = index; dragOffset = 0 }
    public func onDrag(deltaY: CGFloat) {
        guard let index = draggingIndex else { return }
        dragOffset += deltaY
        guard let bounds = boundsByIndex[index] else { return }
        let target = resolveReorderTarget(index: index, draggedCenter: bounds.center + dragOffset, boundsByIndex: boundsByIndex)
        guard target != index, let neighbour = boundsByIndex[target] else { return }
        let newTop = target > index ? bounds.top + neighbour.height : bounds.top - neighbour.height
        let newBounds = ReorderItemBounds(top: newTop, height: bounds.height)
        dragOffset -= newBounds.center - bounds.center
        boundsByIndex[target] = newBounds
        boundsByIndex[index] = ReorderItemBounds(top: target > index ? bounds.top : newTop + bounds.height, height: neighbour.height)
        draggingIndex = target; onMove(index, target)
    }
    public func onDragEnd() { draggingIndex = nil; dragOffset = 0 }
    @discardableResult
    func accessibilityMove(index: Int, delta: Int, count: Int?) -> Bool {
        guard draggingIndex == nil, index >= 0, index < Int.max, delta == -1 || delta == 1 else { return false }
        let target = index + delta
        guard target >= 0 else { return false }
        // Model membership wins over stale geometry when an item has just been hidden.
        if let count {
            guard index < count, target < count else { return false }
        } else {
            guard boundsByIndex[index] != nil, boundsByIndex[target] != nil else { return false }
        }
        onMove(index, target)
        return true
    }
}
private struct ReorderableItem: ViewModifier {
    let state: AppReorderState; let index: Int
    func body(content: Content) -> some View {
        content.onGeometryChange(for: CGRect.self) { $0.frame(in: .named(state.coordinateSpace)) } action: { frame in
            state.updateBounds(index: index, top: frame.minY, height: frame.height)
        }.offset(y: state.draggingIndex == index ? state.dragOffset : 0).zIndex(state.draggingIndex == index ? 1 : 0)
    }
}
private struct ReorderHandle: ViewModifier {
    let state: AppReorderState; let index: Int
    @State private var previous: CGFloat = 0
    @GestureState private var dragging = false
    func body(content: Content) -> some View {
        content.contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 1)
            .updating($dragging) { _, flag, _ in flag = true }
            .onChanged { value in
                if state.draggingIndex == nil { state.onDragStart(index: index); previous = 0 }
                state.onDrag(deltaY: value.translation.height - previous); previous = value.translation.height
            }.onEnded { _ in state.onDragEnd(); previous = 0 })
            .onChange(of: dragging) { _, value in if !value { state.onDragEnd(); previous = 0 } }
    }
}
public extension View {
    func appReorderContainer(state: AppReorderState) -> some View { coordinateSpace(name: state.coordinateSpace) }
    func appReorderableItem(state: AppReorderState, index: Int) -> some View { modifier(ReorderableItem(state: state, index: index)) }
    func appReorderHandle(state: AppReorderState, index: Int) -> some View { modifier(ReorderHandle(state: state, index: index)) }
}
public struct AppReorderHandleIcon: View {
    @Environment(\.appTheme) private var theme
    let state: AppReorderState; let index: Int; let label: String
    let count: Int?
    public init(state: AppReorderState, index: Int, label: String, count: Int? = nil) {
        self.state = state; self.index = index; self.label = label; self.count = count
    }
    private func move(_ delta: Int) {
        state.accessibilityMove(index: index, delta: delta, count: count)
    }
    public var body: some View {
        // AppIcon alone is decorative and hidden from accessibility.
        ZStack {
            AppIcon(.DragHandle, size: AppSettingsDefaults.iconSize).foregroundStyle(theme.colors[.onSurfaceVariant].color)
        }
            .frame(width: AppSettingsDefaults.iconSize + AppSettingsDefaults.handleOverhang * 2, height: AppSettingsDefaults.iconSize + AppSettingsDefaults.handleOverhang * 2)
            .appReorderHandle(state: state, index: index)
            .focusable(count != 1)
            .onKeyPress(.upArrow) { move(-1); return .handled }
            .onKeyPress(.downArrow) { move(1); return .handled }
            .accessibilityElement(children: .ignore).accessibilityLabel("Reorder \(label)")
            .accessibilityValue(count.map { "Position \(index + 1) of \($0)" } ?? "Position \(index + 1)")
            .accessibilityActions {
                if index > 0 { Button("Move up") { move(-1) } }
                if count.map({ index + 1 < $0 }) ?? true { Button("Move down") { move(1) } }
            }
            .accessibilityHidden(count == 1)
    }
}
