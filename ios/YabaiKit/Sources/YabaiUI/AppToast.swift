import Foundation

// Plain Swift message contracts; callers in logic targets need no SwiftUI values.
public enum AppToastIcon: CaseIterable, Sendable { case done, unread, download, removed, added, back, error }
public struct AppToastMessage: Sendable, Identifiable {
    public let id: UUID
    public let text: String; public let icon: AppToastIcon; public let supportingText: String?; public let actionLabel: String?
    public let onAction: (@MainActor @Sendable () -> Void)?
    public let onDismissed: (@MainActor @Sendable () -> Void)?
    public init(text: String, icon: AppToastIcon = .done, supportingText: String? = nil, actionLabel: String? = nil,
                onAction: (@MainActor @Sendable () -> Void)? = nil, onDismissed: (@MainActor @Sendable () -> Void)? = nil) {
        id = UUID(); self.text = text; self.icon = icon; self.supportingText = supportingText
        self.actionLabel = actionLabel; self.onAction = onAction; self.onDismissed = onDismissed
    }
    public var isError: Bool { icon == .error }
    public var durationMillis: Int64 { actionLabel != nil || isError ? 6_000 : 4_000 }
}

// State and view section. Timers belong to the visible host's SwiftUI task lifetime.
import SwiftUI

struct AppShownToast: Sendable, Identifiable { let id: Int64; let message: AppToastMessage }
@MainActor @Observable public final class AppToastState {
    private(set) var current: AppShownToast?
    private var nextId: Int64 = 0
    private(set) var hosts: [UUID] = []
    public private(set) var bottomObstruction: CGFloat = 0
    public init() {}
    public func show(_ message: AppToastMessage) {
        let previous = current
        nextId &+= 1; current = AppShownToast(id: nextId, message: message)
        previous?.message.onDismissed?()
    }
    public func dismiss(_ message: AppToastMessage) {
        guard let shown = current, shown.message.id == message.id else { return }; dismiss(id: shown.id, byAction: false)
    }
    func dismiss(id: Int64, byAction: Bool) {
        guard let shown = current, shown.id == id else { return }
        current = nil; bottomObstruction = 0
        if !byAction { shown.message.onDismissed?() }
    }
    func performAction(_ shown: AppShownToast) {
        // The outgoing view retains its message. Only dismissal is identity-guarded.
        dismiss(id: shown.id, byAction: true)
        shown.message.onAction?()
    }
    func register(_ token: UUID) { hosts.removeAll { $0 == token }; hosts.append(token) }
    func unregister(_ token: UUID) { let active = hosts.last == token; hosts.removeAll { $0 == token }; if active { bottomObstruction = 0 } }
    func updateObstruction(host: UUID, height: CGFloat, bottomPadding: CGFloat) {
        if hosts.last == host { bottomObstruction = current == nil ? 0 : height + bottomPadding + AppToastDefaults.clearance }
    }
}
private struct ToastStateKey: EnvironmentKey { static let defaultValue: AppToastState? = nil }
public extension EnvironmentValues {
    var appToastState: AppToastState? { get { self[ToastStateKey.self] } set { self[ToastStateKey.self] = newValue } }
}
public enum AppToastDefaults {
    public static let minHeight: CGFloat = 48
    public static let cornerRadius: CGFloat = 24
    public static let maxWidth: CGFloat = 480
    public static let actionHeight: CGFloat = 36
    public static let shadowElevation: CGFloat = 8
    public static let bottomPadding: CGFloat = 16
    public static let clearance: CGFloat = 8
    public static let enterRise: CGFloat = 16
    public static let exitDrop: CGFloat = 8
    public static let swipeDistance: CGFloat = 96
    public static func dismissesSwipe(_ translation: CGSize) -> Bool { abs(translation.width) > swipeDistance || translation.height > swipeDistance / 2 }
}
public struct AppToastHost: View {
    @Environment(\.appToastState) private var environmentState
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var token = UUID()
    @State private var held = false
    @State private var height: CGFloat = 0
    let suppliedState: AppToastState?; let bottomPadding: CGFloat; let aboveNavigationBar: Bool
    /// A platform adapter can supply its recommended timeout. nil means indefinite.
    let recommendedTimeout: (@MainActor (AppToastMessage) -> Int64?)?
    public init(state: AppToastState? = nil, bottomPadding: CGFloat = AppToastDefaults.bottomPadding, aboveNavigationBar: Bool = true,
                recommendedTimeout: (@MainActor (AppToastMessage) -> Int64?)? = nil) {
        suppliedState = state; self.bottomPadding = bottomPadding; self.aboveNavigationBar = aboveNavigationBar; self.recommendedTimeout = recommendedTimeout
    }
    public var body: some View {
        if let state = suppliedState ?? environmentState { host(state) }
    }
    private struct TimerKey: Hashable { let id: Int64?; let held: Bool; let voiceOver: Bool }
    private func host(_ state: AppToastState) -> some View {
        let shown = state.hosts.last == token ? state.current : nil
        return ZStack(alignment: .bottom) {
            if let shown {
                AppToast(message: shown.message, onAction: { state.performAction(shown) },
                         onSwipedAway: { state.dismiss(id: shown.id, byAction: false) }, onHeldChanged: { held = $0 })
                    .id(shown.id).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0; state.updateObstruction(host: token, height: height, bottomPadding: bottomPadding) }
                    .transition(.asymmetric(insertion: .offset(y: AppToastDefaults.enterRise).combined(with: .opacity), removal: .offset(y: AppToastDefaults.exitDrop).combined(with: .opacity)))
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .padding(.horizontal, AppLayout.gutter).padding(.bottom, bottomPadding)
            .ignoresSafeArea(.container, edges: aboveNavigationBar ? [] : .bottom)
            .onAppear { state.register(token) }.onDisappear { state.unregister(token) }
            .onChange(of: shown?.id) { _, _ in held = false; state.updateObstruction(host: token, height: height, bottomPadding: bottomPadding) }
            .onChange(of: bottomPadding) { _, _ in state.updateObstruction(host: token, height: height, bottomPadding: bottomPadding) }
            .animation(reduceMotion ? nil : AppMotion.spatial, value: shown?.id)
            .task(id: TimerKey(id: shown?.id, held: held, voiceOver: voiceOver)) {
                guard let shown, !held else { return }
                // iOS has no recommendedTimeoutMillis. VoiceOver keeps the notice reachable until dismissed.
                let millis = recommendedTimeout.map { $0(shown.message) } ?? (voiceOver ? nil : shown.message.durationMillis)
                guard let millis, millis != Int64.max else { return }
                do { try await Task.sleep(for: .milliseconds(max(0, millis))); try Task.checkCancellation() }
                catch { return } // A changed message, hold, or removed host cancels this view-owned timer.
                state.dismiss(id: shown.id, byAction: false)
            }
    }
}
public struct AppToast: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var drag = CGSize.zero
    @GestureState private var held = false
    let message: AppToastMessage; let onAction: () -> Void; let onSwipedAway: () -> Void; let onHeldChanged: (Bool) -> Void
    public init(message: AppToastMessage, onAction: @escaping () -> Void = {}, onSwipedAway: @escaping () -> Void = {}, onHeldChanged: @escaping (Bool) -> Void = { _ in }) {
        self.message = message; self.onAction = onAction; self.onSwipedAway = onSwipedAway; self.onHeldChanged = onHeldChanged
    }
    private var icon: AppIcons {
        switch message.icon { case .done: .Check; case .unread: .History; case .download: .Download; case .removed: .Delete
        case .added: .Add; case .back: .ArrowBack; case .error: .ErrorOutline }
    }
    public var body: some View {
        HStack(spacing: AppLayout.controlInset) {
            AppIcon(icon, size: 20).foregroundStyle(theme.colors[message.isError ? .error : .onSurfaceVariant].color)
            VStack(alignment: .leading, spacing: 0) {
                Text(message.text).appTextStyle(DesignTokens.Typography.bodyMedium.adjusted(size: 14, lineHeight: 18, weight: 600)).lineLimit(2)
                if let line = message.supportingText { Text(line).appTextStyle(DesignTokens.Typography.bodySmall.adjusted(size: 12, weight: 500)).foregroundStyle(theme.colors[.onSurfaceVariant].color).lineLimit(2) }
            }.frame(maxWidth: .infinity, alignment: .leading)
            if let label = message.actionLabel {
                AppButton(label, height: AppToastDefaults.actionHeight, horizontalPadding: 14, containerColor: theme.colors[.primary].color.opacity(0.14),
                          contentColor: theme.colors[.primary].color, textStyle: DesignTokens.Typography.button.adjusted(size: 14, weight: 600), action: onAction)
            }
        }.foregroundStyle(theme.colors[.onSurface].color).padding(.leading, 16).padding(.trailing, message.actionLabel == nil ? 20 : 6).padding(.vertical, 6)
            .frame(minHeight: AppToastDefaults.minHeight)
            .appGlass(in: RoundedRectangle(cornerRadius: AppToastDefaults.cornerRadius), container: .surfaceContainerHighest)
            .shadow(color: AppBookType.coverShadow.opacity(0.35), radius: AppToastDefaults.shadowElevation)
            .offset(x: drag.width, y: max(0, drag.height))
            .opacity(max(0, 1 - max(abs(drag.width), max(0, drag.height)) / (AppToastDefaults.swipeDistance * 2)))
            .simultaneousGesture(DragGesture(minimumDistance: 0).updating($held) { _, state, _ in state = true }
                .updating($drag) { value, state, _ in state = value.translation }
                .onEnded { value in if AppToastDefaults.dismissesSwipe(value.translation) { onSwipedAway() } })
            .onChange(of: held) { _, value in onHeldChanged(value) }
            .animation(reduceMotion ? nil : AppMotion.spatial, value: drag == .zero)
            .accessibilityElement(children: .contain).accessibilityAction(named: "Dismiss", onSwipedAway)
            .onAppear { AccessibilityNotification.Announcement(message.text + (message.supportingText.map { ". " + $0 } ?? "")).post() }
    }
}
private struct ToastAvoiding: ViewModifier {
    @Environment(\.appToastState) private var state
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content.offset(y: -(state?.bottomObstruction ?? 0)).animation(reduceMotion ? nil : AppMotion.spatial, value: state?.bottomObstruction ?? 0)
    }
}
public extension View {
    func appToastAvoiding() -> some View { modifier(ToastAvoiding()) }
}
