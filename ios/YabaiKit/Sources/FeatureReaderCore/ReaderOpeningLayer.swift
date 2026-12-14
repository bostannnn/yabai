import CoreModel
import SwiftUI
import YabaiUI

public let ReaderOpeningWordsDelayMillis: Int64 = 600
public let ReaderOpeningLayerTag = "reader-opening"
public let ReaderErrorTag = "reader-error"
public enum ReaderOpeningDefaults {
  public static let coverWidth: CGFloat = 112
  public static let coverHeight: CGFloat = 168
  public static let coverRadius = DesignTokens.Radius.radiusCover
  public static let coverShadow: CGFloat = 10
  public static let horizontalPadding: CGFloat = 32
  public static let lineTop: CGFloat = 22
  public static let lineWidth: CGFloat = 120
  public static let lineHeight: CGFloat = 3
  public static let lineSegment: CGFloat = 0.34
  public static let lineDuration: Double = 1.2
  public static let wordsHeight: CGFloat = 36
  public static let titleStyle = DesignTokens.Typography.panelTitle.adjusted(
    size: 22, lineHeight: 28, weight: 600)
}
public func appReaderPageColors(theme: AppTheme) -> ReaderPageColors {
  .init(
    page: theme.colors[.background], text: theme.colors[.onBackground],
    number: theme.colors[.outline], raised: theme.colors[.surfaceContainerHigh])
}
public struct ReaderOpeningLayer: View {
  let state: ReaderOpeningState
  let item: ReadableItem
  let cover: ((ReadableItem) -> AnyView)?
  let downloadAgain: ReaderDownloadAgain?
  let onBack: () -> Void
  @State private var awaitingDownload = false
  @State private var replacementFailed = false
  @Environment(\.appTheme) private var theme
  public init(
    state: ReaderOpeningState, item: ReadableItem, cover: ((ReadableItem) -> AnyView)? = nil,
    downloadAgain: ReaderDownloadAgain? = nil, onBack: @escaping () -> Void
  ) {
    self.state = state
    self.item = item
    self.cover = cover
    self.downloadAgain = downloadAgain
    self.onBack = onBack
  }
  public var body: some View {
    let colors = state.colors ?? appReaderPageColors(theme: theme)
    let downloaded = downloadAgain?.isDownloaded(item) == true
    let status: ReaderOpenStatus = awaitingDownload ? .Opening(.Fetching) : state.status
    ZStack {
      if status != .Open {
        ZStack {
          colors.page.color.ignoresSafeArea().contentShape(Rectangle()).onTapGesture {}
          if case .Failed(let failure) = status {
            ReaderErrorContent(
              item: item, colors: colors, failure: failure,
              actions: readerErrorActions(
                failure: failure, canRetry: state.retry != nil,
                canDownloadAgain: (downloaded || replacementFailed) && downloadAgain != nil),
              onAction: { action in
                if action == .TryAgain {
                  state.retry?()
                } else {
                  awaitingDownload = true
                  replacementFailed = false
                }
              }, onBack: onBack)
          } else {
            ReaderOpeningContent(
              item: item, colors: colors, step: openingStep(status), cover: cover,
              wordsAtOnce: awaitingDownload)
          }
          if awaitingDownload {
            VStack {
              ReaderTopBar(title: item.libraryDisplayLabel(), onBack: onBack)
                .padding(ReaderChromeDefaults.compactInset)
              Spacer()
            }
          }
          AppToastHost()
        }.accessibilityElement(children: .contain).accessibilityIdentifier(ReaderOpeningLayerTag).transition(.opacity)
      }
    }.animation(AppMotion.effects, value: status)
      .task(id: awaitingDownload) {
        guard awaitingDownload, let downloadAgain else { return }
        let ready = await downloadAgain.start(item)
        guard !Task.isCancelled else { return }
        awaitingDownload = false
        replacementFailed = !ready
        if ready { state.retry?() }
      }
      .onDisappear { awaitingDownload = false }
  }
  private func openingStep(_ status: ReaderOpenStatus) -> ReaderOpeningStep {
    if case .Opening(let step) = status { return step }
    return .Opening
  }
}
private struct ReaderOpeningContent: View {
  let item: ReadableItem
  let colors: ReaderPageColors
  let step: ReaderOpeningStep
  let cover: ((ReadableItem) -> AnyView)?
  let wordsAtOnce: Bool
  @State private var showWords = false
  var body: some View {
    ReaderOpeningLayout {
      VStack(spacing: ReaderChromeDefaults.noGap) {
        if let cover {
          cover(item).frame(
            width: ReaderOpeningDefaults.coverWidth, height: ReaderOpeningDefaults.coverHeight
          )
          .clipShape(RoundedRectangle(cornerRadius: ReaderOpeningDefaults.coverRadius))
          .shadow(color: AppBookType.coverShadow, radius: ReaderOpeningDefaults.coverShadow)
        }
        Text(item.libraryPrimaryText()).appTextStyle(ReaderOpeningDefaults.titleStyle)
          .foregroundStyle(colors.text.color)
          .multilineTextAlignment(.center).lineLimit(3).padding(.top, AppLayout.sectionGap)
        if let second = item.librarySecondaryText() {
          Text(second).appTextStyle(DesignTokens.Typography.bodyMedium).foregroundStyle(
            colors.number.color
          )
          .lineLimit(1).padding(.top, AppLayout.smallGap)
        }
        AppMovingLine(
          color: colors.text.color, width: ReaderOpeningDefaults.lineWidth,
          height: ReaderOpeningDefaults.lineHeight,
          segment: ReaderOpeningDefaults.lineSegment, duration: ReaderOpeningDefaults.lineDuration
        )
        .padding(.top, ReaderOpeningDefaults.lineTop)
        Text(readerOpeningWords(step: step, source: item.sourceType)).appTextStyle(
          DesignTokens.Typography.button
        )
        .foregroundStyle(colors.number.color).opacity(showWords || wordsAtOnce ? 1 : 0)
        .frame(height: ReaderOpeningDefaults.wordsHeight)
        .accessibilityHidden(!(showWords || wordsAtOnce))
      }.padding(.horizontal, ReaderOpeningDefaults.horizontalPadding)
    }.task {
      do {
        try await Task.sleep(for: .milliseconds(ReaderOpeningWordsDelayMillis))
        try Task.checkCancellation()
      } catch { return }
      withAnimation(AppMotion.effects) { showWords = true }
      AccessibilityNotification.Announcement(
        readerOpeningWords(step: step, source: item.sourceType)
      ).post()
    }
  }
}
private struct ReaderOpeningLayout: Layout {
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    proposal.replacingUnspecifiedDimensions()
  }
  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    guard let content = subviews.first else { return }
    let size = content.sizeThatFits(.init(width: bounds.width, height: nil))
    let top = max(0, bounds.height - size.height) * 0.82 / 1.82
    content.place(
      at: .init(x: bounds.minX, y: bounds.minY + top),
      proposal: .init(width: bounds.width, height: size.height))
  }
}

private struct ReaderErrorContent: View {
  @Environment(\.appTheme) private var theme
  let item: ReadableItem
  let colors: ReaderPageColors
  let failure: ReaderOpenFailure
  let actions: [ReaderErrorAction]
  let onAction: (ReaderErrorAction) -> Void
  let onBack: () -> Void
  var body: some View {
    ZStack(alignment: .top) {
      AppEmptyState(failure.title(), body: failure.reason()) {
        AppEmptyStateBooks(background: colors.page.color)
      } actions: {
        ForEach(actions, id: \.self) { action in
          AppButton(
            action == .TryAgain ? "Try again" : "Download again", containerColor: colors.text.color,
            contentColor: colors.page.color
          ) { onAction(action) }
        }
        AppTonalButton(
          "Back to library", containerColor: colors.text.color.opacity(0.1),
          contentColor: colors.text.color, action: onBack)
      }.environment(\.appTheme, theme.readerErrorTheme(colors)).foregroundStyle(colors.text.color)
        .frame(maxHeight: .infinity).accessibilityIdentifier(ReaderErrorTag)
      ReaderTopBar(title: item.libraryDisplayLabel(), onBack: onBack).padding(
        ReaderChromeDefaults.compactInset)
    }
  }
}
