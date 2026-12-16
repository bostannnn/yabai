import Observation
import SwiftUI
import YabaiUI

public typealias JournalSleep = @MainActor @Sendable (Int64) async throws -> Void

@MainActor @Observable public final class JournalRatingEditorState {
  public private(set) var selectedRating: Int?
  public private(set) var previewRating: Int?
  public private(set) var appearedStars = 0
  public private(set) var feedbackRating: Int?
  public private(set) var feedbackGeneration = 0
  public private(set) var clearFeedbackGeneration = 0
  public private(set) var movedPastTouchSlop = false
  public var onSelected: (Int?) -> Void
  public init(selectedRating: Int? = nil, onSelected: @escaping (Int?) -> Void = { _ in }) {
    self.selectedRating = selectedRating.map { min(MaxRating, max(1, $0)) }
    self.onSelected = onSelected
  }
  public var displayedRating: Int? { previewRating ?? selectedRating }
  public var feedback: String { journalRatingFeedbackLabel(selectedRating: selectedRating, previewRating: previewRating) }
  public var contentDescription: String { journalRatingContentDescription(displayedRating: displayedRating, selectedRating: selectedRating) }
  public func updateSelected(_ value: Int?) {
    let safe = value.map { min(MaxRating, max(1, $0)) }
    if selectedRating != safe { cancelPreview(); selectedRating = safe }
  }
  @discardableResult public func updatePreview(offsetX: Float, slot: Float, gap: Float) -> Int? {
    guard let rating = ratingFromStarRowOffset(offsetX: offsetX, starSlotWidth: slot, starGapWidth: gap) else { return nil }
    previewRating = rating
    if feedbackRating != rating { feedbackGeneration += 1; feedbackRating = rating }
    return rating
  }
  public func drag(to location: CGPoint, from origin: CGPoint, slot: CGFloat, gap: CGFloat) {
    movedPastTouchSlop = movedPastTouchSlop || location.isPastTouchSlopFrom(origin: origin, touchSlop: JournalRatingViewDefaults.touchSlop)
    updatePreview(offsetX: Float(location.x), slot: Float(slot), gap: Float(gap))
  }
  public func releaseDrag() { release(movedPastTouchSlop: movedPastTouchSlop) }
  public func select(_ rating: Int?) { selectedRating = rating; onSelected(rating) }
  public func release(movedPastTouchSlop: Bool) {
    if let previewRating {
      let value = ratingSelectionForRelease(selectedRating: selectedRating, resolvedRating: previewRating, movedPastTouchSlop: movedPastTouchSlop)
      if value == nil { clearFeedbackGeneration += 1 }
      select(value)
    }
    cancelPreview()
  }
  public func cancelPreview() { previewRating = nil; feedbackRating = nil; movedPastTouchSlop = false }
  public func accessibilityClick() { if selectedRating != nil && displayedRating == selectedRating { clearFeedbackGeneration += 1; select(nil) } }
  public func appear(animate: Bool, reduceMotion: Bool, sleep: JournalSleep = { try await Task.sleep(for: .milliseconds($0)) }) async throws {
    if !animate || reduceMotion { appearedStars = MaxStars; return }
    appearedStars = 0
    try await sleep(StarEntranceDelayMillis)
    for index in 0..<MaxStars {
      try Task.checkCancellation()
      appearedStars = index + 1
      if index < MaxStars - 1 { try await sleep(StarEntranceStaggerMillis) }
    }
  }
}

public enum JournalRatingViewDefaults {
  public static let previewScale: CGFloat = 1.08
  public static let rowHeight: CGFloat = 54
  public static let iconInset: CGFloat = 4
  // SwiftUI drag distance corresponding to the native gesture's touch-slop threshold.
  public static let touchSlop: CGFloat = 10
}

public struct JournalRatingEditor: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.appCoverColors) private var coverColors
  @Environment(\.appTheme) private var theme
  public let state: JournalRatingEditorState
  public let layout: JournalRatingLayout
  public let animateIn: Bool
  private let sleep: JournalSleep
  public init(state: JournalRatingEditorState, layout: JournalRatingLayout = .Centered, animateIn: Bool = false,
              sleep: @escaping JournalSleep = { try await Task.sleep(for: .milliseconds($0)) }) {
    self.state = state; self.layout = layout; self.animateIn = animateIn; self.sleep = sleep
  }
  public var body: some View {
    VStack(spacing: layout == .Centered ? AppLayout.headingGap : AppLayout.smallGap) {
      if layout == .Centered { Text(state.feedback).appTextStyle(DesignTokens.Typography.bodyMedium).foregroundStyle(theme.colors.onSurfaceVariant.color) }
      if layout == .Spread {
        HStack { Text("Your rating"); Spacer(); Text(hint) }.appTextStyle(DesignTokens.Typography.bodySmall)
      }
      GeometryReader { geometry in
        let slot = layout == .Centered ? ratingStarSlotSizeFor(geometry.size.width) : finishedStarSlotSizeFor(geometry.size.width)
        let gap = layout == .Centered ? RatingStarGap : layout == .Spread ? finishedStarSpreadGap(geometry.size.width, slot) : FinishedStarGap
        JournalRatingStars(state: state, slot: slot, gap: gap, animateIn: animateIn, finished: layout != .Centered)
          .frame(maxWidth: .infinity)
      }.frame(height: JournalRatingViewDefaults.rowHeight)
      if layout == .Stacked { Text(hint).appTextStyle(AppBookRowDefaults.lineStyle).monospacedDigit().foregroundStyle((coverColors?.content ?? theme.colors.onSurface).color.opacity(0.74)) }
    }.task(id: reduceMotion) { do { try await state.appear(animate: animateIn, reduceMotion: reduceMotion, sleep: sleep) } catch { } }
      .onDisappear { state.cancelPreview() }
  }
  private var hint: String { journalFinishedRatingHint(selectedRating: state.selectedRating, previewRating: state.previewRating) }
}

public typealias JournalFinishedRatingEditor = JournalRatingEditor

public struct JournalRatingStars: View {
  @Environment(\.loopColors) private var colors
  @Environment(\.appTheme) private var theme
  @Environment(\.appCoverColors) private var coverColors
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  @GestureState private var gestureActive = false
  let state: JournalRatingEditorState
  let slot: CGFloat
  let gap: CGFloat
  let animateIn: Bool
  let finished: Bool
  public init(state: JournalRatingEditorState, slot: CGFloat = RatingStarSlotSize, gap: CGFloat = RatingStarGap, animateIn: Bool = false, finished: Bool = false) {
    self.state = state; self.slot = slot; self.gap = gap; self.animateIn = animateIn; self.finished = finished
  }
  public var body: some View {
    HStack(spacing: gap) {
      ForEach(0..<MaxStars, id: \.self) { index in
        let fill = min(2, max(0, (state.displayedRating ?? 0) - index * 2))
        let selected = min(2, max(0, (state.selectedRating ?? 0) - index * 2))
        let active = state.previewRating != nil && fill > 0
        let style = RatingStarStyle(finished: finished, active: selected > 0 || active)
        ZStack {
          AppIcon(.StarBorder, size: max(0, slot - JournalRatingViewDefaults.iconInset))
            .foregroundStyle((finished ? coverColors?.content ?? theme.colors.onSurface : theme.colors.onSurfaceVariant).color.opacity(style.opacity))
          if fill > 0 {
            AppIcon(fill == 2 ? .Star : .StarHalf, size: max(0, slot - JournalRatingViewDefaults.iconInset))
              .foregroundStyle(finished ? theme.colors.primary.color : colors.journalPeak).scaleEffect(active ? JournalRatingViewDefaults.previewScale : 1)
          }
        }.frame(width: slot, height: slot)
          .background(theme.colors.primary.color.opacity(active ? 0.12 : 0), in: Circle())
          .opacity(!animateIn || reduceMotion || index < state.appearedStars ? 1 : 0)
          .scaleEffect(!animateIn || reduceMotion || index < state.appearedStars ? 1 : CGFloat(StarEntranceScale))
          .animation(reduceMotion ? nil : AppMotion.spatialFast, value: state.appearedStars)
          .animation(reduceMotion ? nil : AppMotion.effects, value: state.previewRating)
      }
    }.frame(width: ratingStarRowWidth(starSlotSize: slot, starGap: gap), height: JournalRatingViewDefaults.rowHeight)
      .contentShape(Rectangle())
      .gesture(DragGesture(minimumDistance: 0).updating($gestureActive) { _, active, _ in active = true }.onChanged { value in
        state.drag(to: value.location, from: value.startLocation, slot: slot, gap: gap)
      }.onEnded { value in
        state.drag(to: value.location, from: value.startLocation, slot: slot, gap: gap)
        state.releaseDrag()
      })
      // GestureState resets on cancellation as well as a release (onEnded is not sent on cancel).
      .onChange(of: gestureActive) { _, active in if !active { state.cancelPreview() } }
      .onChange(of: scenePhase) { _, phase in if phase != .active { state.cancelPreview() } }
      .onDisappear { state.cancelPreview() }
      .sensoryFeedback(.selection, trigger: state.feedbackGeneration)
      .sensoryFeedback(.impact(weight: .medium), trigger: state.clearFeedbackGeneration)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(state.contentDescription)
      .accessibilityIdentifier(JournalRatingStarsTag)
      .modifier(JournalRatingClick(state: state))
      .accessibilityActions {
        ForEach(journalRatingAccessibilityActions(selectedRating: state.selectedRating), id: \.label) { action in
          AppTextButton(action.label) { state.select(action.rating) }
        }
      }
  }
}
struct RatingStarStyle {
  let finished: Bool; let active: Bool
  var opacity: Double { finished ? (active ? 0.4 : 0.28) : (active ? 0.58 : 0.45) }
}
private struct JournalRatingClick: ViewModifier {
  let state: JournalRatingEditorState
  @ViewBuilder func body(content: Content) -> some View {
    if state.selectedRating != nil && state.displayedRating == state.selectedRating {
      content.accessibilityAction(.default, state.accessibilityClick)
    } else { content }
  }
}
