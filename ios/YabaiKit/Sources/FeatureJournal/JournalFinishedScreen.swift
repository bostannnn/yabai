import CoreModel
import Foundation
import Observation
import SwiftUI
import FeatureLibrary
import YabaiUI

public struct JournalFinishedNext: Hashable, Sendable {
  public let item: ReadableItem
  public let title: String
  public let label: String
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.item == rhs.item && textKey(lhs.title) == textKey(rhs.title) && textKey(lhs.label) == textKey(rhs.label)
  }
  public func hash(into hasher: inout Hasher) { hasher.combine(item); hasher.combine(textKey(title)); hasher.combine(textKey(label)) }
  public init(item: ReadableItem, title: String, label: String) { self.item = item; self.title = title; self.label = label }
}
public enum JournalFinishedCloseOutcome: Hashable, Sendable { case dismiss, backToLibrary, backToList, readNext }
public struct JournalFinishedSavedState: Codable, Hashable, Sendable {
  public var review: JournalReviewSavedState
  public var noteOpen: Bool
  public init(review: JournalReviewSavedState, noteOpen: Bool) { self.review = review; self.noteOpen = noteOpen }
}
@MainActor @Observable public final class JournalFinishedState {
  public let review: JournalReviewState
  public let rating: JournalRatingEditorState
  public package(set) var next: JournalFinishedNext?
  public let fromList: Bool
  public var noteOpen: Bool
  public private(set) var focusNote = false
  private var initialRating: Int?
  private var initialReviewText: String
  public private(set) var coverShown = false
  public private(set) var closeOutcome: JournalFinishedCloseOutcome?
  public private(set) var presented = true
  private let onSave: (Int?, String) -> Void
  private let onClose: (JournalFinishedCloseOutcome) -> Void
  public init(initialRating: Int? = nil, initialReviewText: String = "", next: JournalFinishedNext? = nil, fromList: Bool = false,
              saved: JournalFinishedSavedState? = nil, onSave: @escaping (Int?, String) -> Void, onClose: @escaping (JournalFinishedCloseOutcome) -> Void) {
    review = saved.map { JournalReviewState(saved: $0.review) } ?? JournalReviewState(initialRating: initialRating, initialReviewText: initialReviewText)
    rating = JournalRatingEditorState(selectedRating: review.selectedRating)
    self.initialRating = initialRating; self.initialReviewText = initialReviewText
    self.next = next; self.fromList = fromList; self.onSave = onSave; self.onClose = onClose
    noteOpen = saved?.noteOpen ?? (nonblank(initialReviewText) != nil)
    rating.onSelected = { [weak self] value in self?.selectRating(value) }
  }
  public var saved: JournalFinishedSavedState { .init(review: review.saved, noteOpen: noteOpen) }
  public var backLabel: String { fromList ? "Back to the list" : "Back to library" }
  public var buttons: [String] { [backLabel] + (next == nil ? [] : ["Read next"]) }
  public func selectRating(_ value: Int?) { review.selectedRating = value; rating.updateSelected(value); onSave(value, review.reviewText) }
  public func openNote() { noteOpen = true; focusNote = true }
  public func noteFocusChanged(_ focused: Bool) { if focused { focusNote = false } }
  /// Repository changes are the rememberSaveable inputs. A host forwards them for this item.
  public func updateEntry(rating: Int?, reviewText: String) {
    guard initialRating != rating || textKey(initialReviewText) != textKey(reviewText) else { return }
    initialRating = rating; initialReviewText = reviewText
    review.selectedRating = rating; review.reviewText = reviewText; self.rating.updateSelected(rating)
  }
  public func requestClose(_ outcome: JournalFinishedCloseOutcome) {
    guard presented else { return }
    closeOutcome = outcome; presented = false
  }
  public func back() { requestClose(fromList ? .backToList : .backToLibrary) }
  public func didDismiss() {
    guard !didClose else { return }
    didClose = true; presented = false
    if shouldSaveJournalReview(initialRating: initialRating, initialReviewText: initialReviewText,
      rating: review.selectedRating, reviewText: review.reviewText) { onSave(review.selectedRating, review.reviewText) }
    onClose(closeOutcome ?? .dismiss)
  }
  private var didClose = false
  public func appear(reduceMotion: Bool, sleep: JournalSleep = { try await Task.sleep(for: .milliseconds($0)) }) async throws {
    guard !coverShown else { return }
    if !reduceMotion { try await sleep(60) }
    try Task.checkCancellation(); coverShown = true
  }
}
public enum JournalFinishedDefaults {
  public static let sheetCoverWidth: CGFloat = 96
  public static let nextCoverWidth: CGFloat = 48
  public static let coverRise: CGFloat = 12
  public static let buttonHeight: CGFloat = 48
  public static let sheetTop: CGFloat = 4
  public static let coverGap: CGFloat = 20
  public static let noteGap: CGFloat = 16
  public static let noteButtonHeight: CGFloat = 40
  public static let nextGap: CGFloat = 20
  public static let nextPadding: CGFloat = 12
  public static let buttonPadding: CGFloat = 18
  public static let coverShadow: CGFloat = 12
}
public enum JournalFinishedLayout: Sendable { case Beside, Card, Sheet }
public func journalFinishedCardLayout(windowWidth: CGFloat) -> JournalFinishedLayout { windowWidth >= 688 ? .Beside : .Card }

public struct JournalFinishedScreen: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.appTheme) private var theme
  @Bindable private var review: JournalReviewState
  public let state: JournalFinishedState
  let item: ReadableItem; let title: String; let subtitle: String?; let colors: AppCoverColors
  private var rating: JournalRatingEditorState { state.rating }
  let sleep: JournalSleep
  let provider: LibraryCoverURLProvider; let visible: LibraryCoverVisibleAction
  public init(item: ReadableItem, title: String, subtitle: String?, colors: AppCoverColors, state: JournalFinishedState,
              coverImageUrlProvider: @escaping LibraryCoverURLProvider = { item, _ in item.coverUrl }, onCoverVisible: @escaping LibraryCoverVisibleAction = { _, _ in },
              sleep: @escaping JournalSleep = { try await Task.sleep(for: .milliseconds($0)) }) {
    self.item = item; self.title = title; self.subtitle = subtitle; self.colors = colors; self.state = state; review = state.review
    self.sleep = sleep
    provider = coverImageUrlProvider; visible = onCoverVisible
  }
  public var body: some View {
    AppCoverAccentTheme(colors: colors) {
      VStack(spacing: .zero) {
        cover(item, variant: .Grid).frame(width: JournalFinishedDefaults.sheetCoverWidth, height: JournalFinishedDefaults.sheetCoverWidth * 1.5)
          .shadow(color: AppBookType.coverShadow, radius: JournalFinishedDefaults.coverShadow)
          .offset(y: state.coverShown || reduceMotion ? 0 : JournalFinishedDefaults.coverRise)
          .opacity(state.coverShown || reduceMotion ? 1 : 0)
          .animation(reduceMotion ? nil : AppMotion.spatial, value: state.coverShown)
        VStack(spacing: AppLayout.smallGap) {
          Text("Finished").appTextStyle(AppJournalTypography.caption).foregroundStyle(colors.accent.color)
          Text(title).appTextStyle(AppJournalTypography.finishedTitle).lineLimit(3)
          if let subtitle { Text(subtitle).appTextStyle(AppJournalTypography.author).lineLimit(2).foregroundStyle(colors.content.color.opacity(0.74)) }
        }.frame(maxWidth: .infinity).multilineTextAlignment(.center).padding(.top, JournalFinishedDefaults.coverGap)
        JournalRatingEditor(state: rating, layout: .Stacked, animateIn: true, sleep: sleep).padding(.top, JournalFinishedDefaults.coverGap)
        note.padding(.top, JournalFinishedDefaults.noteGap)
        if let next = state.next { nextStrip(next).padding(.top, AppLayout.sectionGap) }
        actions.padding(.top, AppLayout.sectionGap)
      }.padding(.horizontal, AppLayout.inset).padding(.top, JournalFinishedDefaults.sheetTop).padding(.bottom, AppLayout.inset)
        .frame(maxWidth: .infinity).foregroundStyle(colors.content.color).libraryCoverTint(colors: colors)
    }.task(id: reduceMotion) { do { try await state.appear(reduceMotion: reduceMotion, sleep: sleep) } catch { } }
      .onChange(of: state.review.selectedRating) { _, value in rating.updateSelected(value) }
  }
  @ViewBuilder private var note: some View {
    if state.noteOpen {
      AppTextField("Private note", value: $review.reviewText, placeholder: "Only you can see this", focusRequest: state.focusNote,
        contentColor: colors.content.color, labelBackground: colors.tintStart.color,
        onFocusChanged: state.noteFocusChanged, minLines: 3)
    } else {
      AppButton(height: JournalFinishedDefaults.noteButtonHeight, horizontalPadding: AppLayout.gridGap,
        containerColor: colors.content.color.opacity(isAppThemeDark(theme) ? 0.10 : 0.08), contentColor: colors.content.color,
        textStyle: AppTypography.dialogAction, action: state.openNote) {
          HStack(spacing: AppLayout.headingGap) { AppIcon(.Edit, size: AppLayout.smallIcon); Text("Add a private note").lineLimit(1) }
      }
    }
  }
  private func nextStrip(_ next: JournalFinishedNext) -> some View {
    HStack(spacing: AppBookRowDefaults.coverGap) {
      cover(next.item, variant: .ShelfRow).frame(width: JournalFinishedDefaults.nextCoverWidth, height: JournalFinishedDefaults.nextCoverWidth * 1.5)
      VStack(alignment: .leading, spacing: AppLayout.tinyGap) {
        Text(next.label).appTextStyle(AppJournalTypography.smallLine).foregroundStyle(colors.content.color.opacity(0.74)).lineLimit(1)
        Text(next.title).appTextStyle(AppBookRowDefaults.titleStyle).lineLimit(2)
      }.frame(maxWidth: .infinity, alignment: .leading)
    }.padding(JournalFinishedDefaults.nextPadding)
      .background(theme.colors.surfaceContainerLowest.color.opacity(isAppThemeDark(theme) ? 0.30 : 0.55), in: RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusContainer))
  }
  private var actions: some View {
    HStack(spacing: AppLayout.actionGap) {
      AppButton(state.backLabel, height: JournalFinishedDefaults.buttonHeight, horizontalPadding: JournalFinishedDefaults.buttonPadding,
        containerColor: state.next == nil ? colors.accent.color : colors.content.color.opacity(isAppThemeDark(theme) ? 0.12 : 0.10),
        contentColor: state.next == nil ? colors.onAccent.color : colors.content.color, textStyle: AppTypography.dialogAction) { state.back() }
        .lineLimit(1).frame(maxWidth: .infinity)
      if state.next != nil {
        AppButton(height: JournalFinishedDefaults.buttonHeight, horizontalPadding: JournalFinishedDefaults.buttonPadding,
          containerColor: colors.accent.color, contentColor: colors.onAccent.color, textStyle: AppTypography.dialogAction,
          action: { state.requestClose(.readNext) }) {
            HStack(spacing: AppLayout.headingGap) { AppIcon(.MenuBook, size: AppLayout.smallIcon); Text("Read next").lineLimit(1) }
        }.frame(maxWidth: .infinity)
      }
    }.environment(\.appButtonFullWidth, true)
  }
  private func cover(_ item: ReadableItem, variant: LibraryCoverImageVariant) -> some View { VisibleResolvedLibraryCover(item: item, coverImageUrlProvider: provider, onCoverVisible: visible, imageVariant: variant) }
}

/// The root hosts this across reader and shell destinations. Completion is delivered after the native sheet hides.
public extension View {
  func journalFinishedSheet(state: JournalFinishedState, item: ReadableItem, title: String, subtitle: String?, colors: AppCoverColors,
    coverImageUrlProvider: @escaping LibraryCoverURLProvider = { item, _ in item.coverUrl }, onCoverVisible: @escaping LibraryCoverVisibleAction = { _, _ in },
    dialog: AnyView? = nil) -> some View {
    AppCoverAccentTheme(colors: colors) { appSheet(isPresented: Binding(get: { state.presented }, set: { if !$0 { state.requestClose(.dismiss) } }), title: nil, height: .content, onDismiss: state.didDismiss) {
      JournalFinishedScreen(item: item, title: title, subtitle: subtitle, colors: colors, state: state, coverImageUrlProvider: coverImageUrlProvider, onCoverVisible: onCoverVisible)
        .background { dialog }
    } }
  }
}
