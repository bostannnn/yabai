import CoreModel
import SwiftUI
import YabaiUI

struct TranslationPanelModel {
  enum Phase: Equatable {
    case pick
    case prompt(String, String)
    case downloading(String)
    case translating, done
    case failed(String)
  }
  let phase: Phase
  let asCard: Bool
  let follows: Bool
  let bounds: CGRect?
  let from: String
  let to: String?
  let fromName: String
  let toName: String
  let source: String
  let headword: Bool
  let passage: Bool
  var result: String?
  var sentence: String?
  var originalSentence: String?
  var caption: String?
  var provider: TranslationProvider
  var showProvider: Bool

  init(_ value: TextSelectionTranslation, state: TranslationState, expanded: Bool) {
    let selection = value.selection
    headword = selection.isShort
    follows = selection.followsSelection
    asCard = !expanded && (headword || follows)
    passage = !asCard && !headword
    bounds = selection.bounds
    from = value.from
    to = value.to
    fromName = TranslationLanguages.displayName(value.from)
    toName = value.to.map { TranslationLanguages.displayName($0) } ?? TranslationCopy.To
    source = trimmed(selection.text)
    provider = state.provider
    showProvider = !asCard
    switch value.phase {
    case .PickLanguage: phase = .pick
    case .NeedsDownload(let tags):
      let names = tags.map { TranslationLanguages.displayName($0) }
      phase = .prompt(
        TranslationCopy.downloadTitle(names: names),
        TranslationCopy.downloadBody(count: names.count))
    case .Downloading(let tags):
      phase = .downloading(
        TranslationCopy.gettingReady(names: tags.map { TranslationLanguages.displayName($0) }))
    case .Translating: phase = .translating
    case .Done(let text, let context, let by, let fallback):
      phase = .done
      result = text
      provider = by
      showProvider = true
      if !passage {
        sentence = context
        if !asCard && context != nil { originalSentence = selection.sentence ?? "" }
      }
      if let fallback, let to {
        caption = try? TranslationCopy.fellBack(failure: fallback, from: from, to: to)
      }
    case .Failed(let reason):
      showProvider = true
      switch reason {
      case .Download: phase = .failed(TranslationCopy.DownloadFailed)
      case .Translate: phase = .failed(TranslationCopy.TranslateFailed)
      case .DeepL: phase = .failed(TranslationCopy.DeepLFailedTranslate)
      }
    }
  }

  func anchor(_ origin: CGPoint) -> CGRect? {
    bounds?.offsetBy(dx: -origin.x, dy: -origin.y)
  }

  var clearance: AppAnchoredCardClearance {
    follows ? Self.selectionClearance : .init()
  }

  // iOS puts its Copy menu above the words or, past the lower handle, below them.
  private static let selectionClearance = AppAnchoredCardClearance(above: 56, below: 56, beside: 24)

  static func sheetBodyHeight(_ size: CGSize, windowHeight: CGFloat? = nil) -> CGFloat {
    let frame = appFloatingPanelFrame(container: size, contentHeight: size.height, windowHeight: windowHeight)
    let handle =
      resolveAppFloatingPanelLayout(container: size).mode == .bottomSheet
      ? AppLayout.gridGap : .zero
    return max(.zero, frame.height - AppLayout.rowHeight - handle)
  }
}

struct TranslationLanguageRow: View {
  let owner: ReaderTranslationOverlayState
  let panel: TranslationPanelModel
  @Environment(\.loopColors) private var colors
  var body: some View {
    HStack(spacing: .zero) {
      pill(panel.fromName, .from)
      AppIconButton(
        .SwapHoriz, label: TranslationCopy.Swap, enabled: panel.to != nil,
        action: owner.session.swap)
      pill(panel.toName, .into, emphasised: panel.to == nil)
      if panel.asCard { AppIconButton(.Close, label: TranslationCopy.Close, action: owner.close) }
    }.background { Capsule().fill(colors.raised) }
  }

  private func pill(
    _ name: String, _ purpose: TranslationLanguageMenuState.Purpose, emphasised: Bool = false
  ) -> some View {
    AppButton(
      kind: .text, horizontalPadding: AppLayout.controlInset,
      containerColor: emphasised ? colors.wash : nil,
      contentColor: emphasised ? colors.onWash : nil,
      action: { owner.menu.show(purpose) }
    ) {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: AppLayout.smallGap) {
          Text(name).lineLimit(1)
          AppIcon(.KeyboardArrowDown, size: AppLayout.smallIcon)
        }.fixedSize(horizontal: true, vertical: false)
        Text((purpose == .from ? panel.from : panel.to ?? name).uppercased()).lineLimit(1)
      }.accessibilityLabel(name)
    }.environment(\.appButtonFullWidth, true)
  }
}

struct TranslationPhaseBody: View {
  let owner: ReaderTranslationOverlayState
  let panel: TranslationPanelModel
  var inSheet = false
  @Environment(\.loopColors) private var colors
  @Environment(\.appTheme) private var theme

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.controlInset) {
      switch panel.phase {
      case .pick: caption(TranslationCopy.PickTo)
      case .prompt(let title, let text):
        selected(full: false)
        heading(title)
        message(text)
        buttons(TranslationCopy.NotNow, TranslationCopy.Download, owner.session.download)
      case .downloading(let title):
        selected(full: false)
        heading(title)
        AppLinearProgress()
        message(TranslationCopy.KeepReading)
        AppTextButton(TranslationCopy.Hide, action: owner.close).frame(
          maxWidth: .infinity, alignment: .trailing)
      case .translating:
        selected(full: !panel.asCard)
        skeleton(0.6, height: Self.headlineHeight)
        skeleton(0.9, height: Self.lineHeight)
        skeleton(0.7, height: Self.lineHeight)
      case .done:
        selected(full: panel.passage)
        if panel.passage {
          AppDivider()
          caption(panel.toName)
        }
        if let result = panel.result {
          Text(result).loopText(
            panel.headword ? LoopType.title : LoopType.synopsis)
            .foregroundStyle(panel.headword ? colors.action : colors.onBackground)
        }
        if let reason = panel.caption { caption(reason) }
        else if inSheet && panel.provider == .Device { caption(TranslationCopy.OnThisDevice) }
        if let sentence = panel.sentence {
          AppDivider()
          Text(TranslationCopy.InThisSentence).appTextStyle(DesignTokens.Typography.rowTitle)
          if let original = panel.originalSentence { caption(original) }
          HStack(spacing: AppLayout.controlInset) {
            Rectangle().fill(colors.edge).frame(width: AppLayout.smallGap)
            Text(sentence).loopText(LoopType.synopsis)
          }.fixedSize(horizontal: false, vertical: true)
        }
      case .failed(let reason):
        selected(full: false)
        heading(TranslationCopy.CouldntTranslate)
        message(reason)
        buttons(TranslationCopy.Close, TranslationCopy.TryAgain, owner.session.retry)
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }

  @ViewBuilder private func selected(full: Bool) -> some View {
    if full { caption(TranslationCopy.Selected) }
    Text(panel.source).loopText(LoopType.synopsis)
      .foregroundStyle(colors.muted).lineLimit(full ? nil : 2)
  }
  private func heading(_ text: String) -> some View {
    Text(text).loopText(LoopType.compactTitle)
      .multilineTextAlignment(.center).frame(maxWidth: .infinity)
      .accessibilityAddTraits(.isHeader)
  }
  private func message(_ text: String) -> some View {
    caption(text).multilineTextAlignment(.center).frame(maxWidth: .infinity)
  }
  private func caption(_ text: String) -> some View {
    Text(text).appTextStyle(DesignTokens.Typography.bodyMedium).foregroundStyle(
      theme.colors[.onSurfaceVariant].color)
  }
  @ViewBuilder private func buttons(_ dismiss: String, _ title: String, _ action: @escaping () -> Void)
    -> some View
  {
    if inSheet {
      LoopPrimaryAction(title, icon: .ArrowForward, action: action)
      if dismiss != TranslationCopy.Close {
        AppTextButton(dismiss, action: owner.close).frame(maxWidth: .infinity)
      }
    } else {
      HStack(spacing: AppLayout.headingGap) {
        Spacer(minLength: .zero)
        AppTextButton(dismiss, action: owner.close)
        AppButton(title, action: action)
      }
    }
  }
  private static let headlineHeight: CGFloat = 26
  private static let lineHeight: CGFloat = 14
  private func skeleton(_ fraction: CGFloat, height: CGFloat) -> some View {
    GeometryReader { proxy in
      RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusInner)
        .fill(theme.colors[.surfaceContainerHighest].color)
        .frame(width: proxy.size.width * fraction).appSkeletonPulse()
    }.frame(height: height).accessibilityHidden(true)
  }
}

struct TranslationCardFooter: View {
  let owner: ReaderTranslationOverlayState
  let panel: TranslationPanelModel
  var body: some View {
    HStack(spacing: .zero) {
      ProviderChip(owner: owner, shown: panel.provider)
      Spacer(minLength: .zero)
      if panel.result != nil {
        AppTextButton(TranslationCopy.Copy, action: owner.copy)
        AppTextButton(TranslationCopy.OpenFull, action: owner.openFull)
      }
    }
  }
}

struct TranslationSheetFooter: View {
  let owner: ReaderTranslationOverlayState
  let panel: TranslationPanelModel
  @Environment(\.loopColors) private var colors
  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.controlInset) {
      ProviderChip(owner: owner, shown: panel.provider, row: true)
      if let result = panel.result {
        HStack(spacing: AppLayout.headingGap) {
          AppButton(TranslationCopy.Copy, action: owner.copy)
            .environment(\.appButtonFullWidth, true)
          ShareLink(item: result) {
            HStack(spacing: AppLayout.smallGap) {
              Text(TranslationCopy.OpenIn).appTextStyle(LoopControlType.action)
              AppIcon(.OpenInNew, size: AppLayout.smallIcon).accessibilityHidden(true)
            }.foregroundStyle(colors.onBackground)
              .frame(maxWidth: .infinity, minHeight: AppLayout.buttonHeight, maxHeight: .infinity)
              .background(colors.raised, in: Capsule())
          }.buttonStyle(.plain)
        }.fixedSize(horizontal: false, vertical: true)
      }
    }
  }
}

private struct ProviderChip: View {
  @Bindable var owner: ReaderTranslationOverlayState
  let shown: TranslationProvider
  var row = false
  @State private var addKey = false
  @Environment(\.loopColors) private var colors
  var body: some View {
    AppMenu(expanded: $owner.providerOpen, onDismiss: {
      if addKey {
        addKey = false
        owner.pickProvider(.DeepL)
      }
    }) {
      if row {
        AppSettingsRow(TranslationCopy.TranslateWith,
          supporting: shown == .DeepL ? TranslationCopy.DeepL : TranslationCopy.ThisTablet,
          onClick: { owner.providerOpen = true }).appSettingsRowsOnGround()
      } else {
        AppButton(
        kind: .tonal, horizontalPadding: AppLayout.actionGap,
        containerColor: colors.raised, contentColor: colors.onBackground, textStyle: DesignTokens.Typography.labelMedium,
        action: { owner.providerOpen = true }
      ) {
        HStack(spacing: AppLayout.tinyGap) {
          AppIcon(shown == .DeepL ? .Public : .TabletAndroid, size: AppLayout.gridGap)
            .padding(.trailing, AppLayout.smallGap)
          ViewThatFits(in: .horizontal) {
            HStack(spacing: AppLayout.tinyGap) {
              Text(shown == .DeepL ? TranslationCopy.DeepL : TranslationCopy.ThisTablet).lineLimit(1)
              AppIcon(.KeyboardArrowDown, size: AppLayout.gridGap)
            }.fixedSize(horizontal: true, vertical: false)
            AppIcon(.KeyboardArrowDown, size: AppLayout.gridGap)
          }
        }
      }.accessibilityLabel(shown == .DeepL ? TranslationCopy.DeepL : TranslationCopy.ThisTablet)
      .accessibilityHint(
        shown == .Device ? TranslationCopy.OnThisDevice : TranslationCopy.TranslateWith)
      }
    } content: {
      AppMenuHeading(TranslationCopy.TranslateWith)
      AppMenuChoiceItem(
        owner.state.deepL.hasKey ? TranslationCopy.DeepL : TranslationCopy.AddDeepL,
        selected: owner.state.provider == .DeepL
      ) {
        if owner.state.deepL.hasKey { owner.pickProvider(.DeepL) }
        else { addKey = true; owner.providerOpen = false }
      }
      AppMenuItem(
        TranslationCopy.ThisTablet, supporting: "Private, offline",
        leadingIcon: owner.state.provider == .Device ? .Check : nil
      ) { owner.pickProvider(.Device) }
    }
  }
}
