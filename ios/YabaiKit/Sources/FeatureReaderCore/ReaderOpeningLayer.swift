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
    size: 22, lineHeight: 28, weight: AppWeight.strong)
}
public func appReaderPageColors(theme: AppTheme) -> ReaderPageColors {
  .init(
    page: theme.colors[.background], text: theme.colors[.onBackground],
    number: theme.colors[.outline], raised: theme.colors[.surfaceContainerHigh])
}
public struct ReaderOpeningLayer: View {
  let state: ReaderOpeningState
  let retrying: Bool
  let item: ReadableItem
  let cover: ((ReadableItem) -> AnyView)?
  let downloadAgain: ReaderDownloadAgain?
  let onChooseFile: (() -> Void)?
  let onReconnect: (() -> Void)?
  let onBack: () -> Void
  @State private var awaitingDownload = false
  @State private var replacementFailed = false
  @Environment(\.appTheme) private var theme
  public init(
    state: ReaderOpeningState, item: ReadableItem, retrying: Bool = false, cover: ((ReadableItem) -> AnyView)? = nil,
    downloadAgain: ReaderDownloadAgain? = nil, onChooseFile: (() -> Void)? = nil,
    onReconnect: (() -> Void)? = nil, onBack: @escaping () -> Void
  ) {
    self.state = state
    self.retrying = retrying
    self.item = item
    self.cover = cover
    self.downloadAgain = downloadAgain
    self.onChooseFile = onChooseFile
    self.onReconnect = onReconnect
    self.onBack = onBack
  }
  public var body: some View {
    let colors = state.colors ?? appReaderPageColors(theme: theme)
    let downloaded = downloadAgain?.isDownloaded(item) == true
    let status: ReaderOpenStatus = awaitingDownload ? .Opening(.Fetching) : state.status
    let ground: Color = if case .Failed = status { theme.colors[.background].color } else { colors.page.color }
    ZStack {
      if status != .Open {
        ZStack {
          ground.ignoresSafeArea().contentShape(Rectangle()).onTapGesture {}
          if case .Failed(let failure) = status {
            let action = readerErrorActions(
              failure: failure, canRetry: state.retry != nil,
              canDownloadAgain: (downloaded || replacementFailed) && downloadAgain != nil,
              canReconnect: onReconnect != nil
            ).first
            ReaderRecovery(
              item: item, failure: failure, downloaded: action == .DownloadAgain, cover: cover,
              primary: primaryAction(action, failure: failure), onBack: onBack)
          } else {
            ReaderOpeningContent(
              item: item, colors: colors, step: openingStep(status), cover: cover,
              wordsAtOnce: awaitingDownload, onBack: onBack)
          }
          AppToastHost()
        }.accessibilityElement(children: .contain).accessibilityIdentifier(ReaderOpeningLayerTag).transition(.opacity)
      }
    }.animation(AppMotion.effects, value: status)
      .task(latest: awaitingDownload) {
        guard awaitingDownload, let downloadAgain else { return }
        let ready = await downloadAgain.start(item)
        guard !Task.isCancelled else { return }
        awaitingDownload = false
        replacementFailed = !ready
        if ready { state.retry?() }
      }
      .onDisappear { awaitingDownload = false }
  }
  private func primaryAction(_ action: ReaderErrorAction?, failure: ReaderOpenFailure) -> ReaderRecoveryAction? {
    guard let action else {
      guard failure.canChooseFile(item.sourceType), let onChooseFile else { return nil }
      return ReaderRecoveryAction(label: failure == .LocalFileGone ? "Import again" : "Choose another file") {
        onBack()
        onChooseFile()
      }
    }
    return ReaderRecoveryAction(label: retrying ? "Opening…" : action.label, enabled: !retrying) {
      switch action {
      case .TryAgain: state.retry?()
      case .Reconnect: onReconnect?()
      case .DownloadAgain:
        awaitingDownload = true
        replacementFailed = false
      }
    }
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
  let onBack: () -> Void
  @State private var showWords = false
  var body: some View {
    GeometryReader { proxy in
      ScrollView {
        ReaderOpeningLayout(minHeight: proxy.size.height) {
          content
        }
      }.scrollBounceBehavior(.basedOnSize)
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

  private var content: some View {
    let visible = showWords || wordsAtOnce
    return VStack(spacing: ReaderChromeDefaults.noGap) {
      if let cover {
        cover(item).frame(
          width: ReaderOpeningDefaults.coverWidth, height: ReaderOpeningDefaults.coverHeight
        )
        .clipShape(RoundedRectangle(cornerRadius: ReaderOpeningDefaults.coverRadius))
        .shadow(color: AppBookType.coverShadow, radius: ReaderOpeningDefaults.coverShadow)
      }
      Text(item.libraryPrimaryText()).loopText(LoopType.openingTitle)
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
      VStack(spacing: ReaderChromeDefaults.noGap) {
        Text(readerOpeningWords(step: step, source: item.sourceType))
          .appTextStyle(DesignTokens.Typography.button)
          .foregroundStyle(colors.number.color)
          .frame(minHeight: ReaderOpeningDefaults.wordsHeight)
        AppTextButton("Back", contentColor: colors.text.color, action: onBack)
          .frame(minHeight: AppLayout.iconTouchSize)
      }
      .opacity(visible ? 1 : 0)
      .allowsHitTesting(visible)
      .accessibilityHidden(!visible)
    }.padding(.horizontal, ReaderOpeningDefaults.horizontalPadding)
  }
}
private struct ReaderOpeningLayout: Layout {
  let minHeight: CGFloat
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let size = subviews.first?.sizeThatFits(.init(width: proposal.width, height: nil)) ?? .zero
    return CGSize(width: proposal.width ?? size.width, height: max(minHeight, size.height))
  }
  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    guard let content = subviews.first else { return }
    let size = content.sizeThatFits(.init(width: bounds.width, height: nil))
    let top = max(0, bounds.height - size.height) * 0.82 / 1.82
    content.place(
      at: .init(x: bounds.midX, y: bounds.minY + top), anchor: .top,
      proposal: .init(width: bounds.width, height: size.height))
  }
}
