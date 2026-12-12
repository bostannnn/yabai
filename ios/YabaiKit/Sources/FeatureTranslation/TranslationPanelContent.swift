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

  func anchor(_ origin: CGPoint) -> CGRect? { bounds?.offsetBy(dx: -origin.x, dy: -origin.y) }

  static func sheetBodyHeight(_ size: CGSize) -> CGFloat {
    let frame = appFloatingPanelFrame(container: size, contentHeight: size.height)
    let handle =
      resolveAppFloatingPanelLayout(container: size).mode == .bottomSheet
      ? AppLayout.gridGap : .zero
    return max(.zero, frame.height - AppLayout.rowHeight - handle)
  }
}

struct TranslationLanguageRow: View {
  let owner: ReaderTranslationOverlayState
  let panel: TranslationPanelModel
  @Environment(\.appTheme) private var theme
  var body: some View {
    HStack(spacing: .zero) {
      TranslationLanguageMenu(
        menu: owner.menu, purpose: .from, title: TranslationCopy.TranslateFrom,
        selected: panel.from, onPick: owner.pickFrom
      ) {
        pill(panel.fromName, .from)
      }
      AppIconButton(
        .SwapHoriz, label: TranslationCopy.Swap, enabled: panel.to != nil,
        action: owner.session.swap)
      TranslationLanguageMenu(
        menu: owner.menu, purpose: .into, title: TranslationCopy.TranslateInto,
        selected: panel.to, onPick: owner.pickTo
      ) {
        pill(panel.toName, .into, emphasised: panel.to == nil)
      }
      Spacer(minLength: .zero)
      if panel.asCard { AppIconButton(.Close, label: TranslationCopy.Close, action: owner.close) }
    }
  }

  private func pill(
    _ name: String, _ purpose: TranslationLanguageMenuState.Purpose, emphasised: Bool = false
  ) -> some View {
    AppButton(
      kind: .tonal, horizontalPadding: AppLayout.controlInset,
      containerColor: emphasised ? theme.colors[.primaryContainer].color : nil,
      contentColor: emphasised ? theme.colors[.onPrimaryContainer].color : nil,
      action: { owner.menu.show(purpose) }
    ) {
      HStack(spacing: AppLayout.smallGap) {
        Text(name).lineLimit(1)
        AppIcon(.KeyboardArrowDown, size: AppLayout.smallIcon)
      }
    }
  }
}

struct TranslationPhaseBody: View {
  let owner: ReaderTranslationOverlayState
  let panel: TranslationPanelModel
  @Environment(\.appTheme) private var theme

  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.controlInset) {
      switch panel.phase {
      case .pick: caption(TranslationCopy.PickTo)
      case .prompt(let title, let message):
        heading(title)
        caption(message)
        buttons(TranslationCopy.NotNow, TranslationCopy.Download, owner.session.download)
      case .downloading(let title):
        heading(title)
        AppLinearProgress()
        caption(TranslationCopy.KeepReading)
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
          Text(result).appTextStyle(
            panel.headword ? AppTypography.dialogTitle : DesignTokens.Typography.bodyLarge)
        }
        if let reason = panel.caption { caption(reason) }
        if let sentence = panel.sentence {
          AppDivider()
          caption(TranslationCopy.InThisSentence)
          if let original = panel.originalSentence { caption(original) }
          Text(sentence).appTextStyle(DesignTokens.Typography.bodyLarge)
        }
      case .failed(let reason):
        heading(TranslationCopy.CouldntTranslate)
        caption(reason)
        buttons(TranslationCopy.Close, TranslationCopy.TryAgain, owner.session.retry)
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }

  @ViewBuilder private func selected(full: Bool) -> some View {
    if full { caption(TranslationCopy.Selected) }
    caption(panel.source).lineLimit(full ? nil : 2)
  }
  private func heading(_ text: String) -> some View {
    Text(text).appTextStyle(DesignTokens.Typography.rowTitle)
  }
  private func caption(_ text: String) -> some View {
    Text(text).appTextStyle(DesignTokens.Typography.bodyMedium).foregroundStyle(
      theme.colors[.onSurfaceVariant].color)
  }
  private func buttons(_ dismiss: String, _ title: String, _ action: @escaping () -> Void)
    -> some View
  {
    HStack(spacing: AppLayout.headingGap) {
      Spacer(minLength: .zero)
      AppTextButton(dismiss, action: owner.close)
      AppButton(title, action: action)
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
  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.controlInset) {
      ProviderChip(owner: owner, shown: panel.provider)
      HStack(spacing: AppLayout.headingGap) {
        AppButton(
          TranslationCopy.CopyTranslation, enabled: panel.result != nil,
          horizontalPadding: AppLayout.headingGap, action: owner.copy
        )
        .environment(\.appButtonFullWidth, true)
        ShareLink(item: panel.result ?? "") {
          Text(TranslationCopy.OpenIn).appTextStyle(DesignTokens.Typography.button)
            .frame(maxWidth: .infinity).frame(height: AppLayout.buttonHeight)
        }.buttonStyle(
          AppPress(container: .surfaceContainerHighest, foreground: .onSurface, morphPill: true)
        )
        .disabled(panel.result == nil)
      }
    }
  }
}

private struct ProviderChip: View {
  @Bindable var owner: ReaderTranslationOverlayState
  let shown: TranslationProvider
  var body: some View {
    AppMenu(expanded: $owner.providerOpen) {
      AppButton(
        kind: .tonal, horizontalPadding: AppLayout.actionGap,
        textStyle: DesignTokens.Typography.labelMedium,
        action: { owner.providerOpen = true }
      ) {
        HStack(spacing: AppLayout.tinyGap) {
          AppIcon(shown == .DeepL ? .Public : .TabletAndroid, size: AppLayout.gridGap)
            .padding(.trailing, AppLayout.smallGap)
          Text(shown == .DeepL ? TranslationCopy.DeepL : TranslationCopy.ThisTablet).lineLimit(1)
          AppIcon(.KeyboardArrowDown, size: AppLayout.gridGap)
        }
      }.accessibilityHint(
        shown == .Device ? TranslationCopy.OnThisDevice : TranslationCopy.TranslateWith)
    } content: {
      AppMenuHeading(TranslationCopy.TranslateWith)
      AppMenuChoiceItem(
        owner.state.deepL.hasKey ? TranslationCopy.DeepL : TranslationCopy.AddDeepL,
        selected: owner.state.provider == .DeepL
      ) { owner.pickProvider(.DeepL) }
      AppMenuItem(
        TranslationCopy.ThisTablet, supporting: "Private, offline",
        leadingIcon: owner.state.provider == .Device ? .Check : nil
      ) { owner.pickProvider(.Device) }
    }
  }
}
