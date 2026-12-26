import CoreModel
import SwiftUI
import YabaiUI

#if os(iOS)
  import UIKit
#elseif os(macOS)
  import AppKit
#endif

@MainActor @Observable
final class ReaderTranslationOverlayState {
  let session: TranslationSession
  let service: TranslationService
  let menu: TranslationLanguageMenuState
  private let paste: @MainActor (String) -> Void
  private(set) var current: TextSelectionTranslation?
  private(set) var state: TranslationState
  private(set) var expanded = false
  private(set) var panel: TranslationPanelModel?
  var providerOpen = false
  var dialog: DeepLKeyDialogState?

  init(
    session: TranslationSession, service: TranslationService,
    paste: @escaping @MainActor (String) -> Void = copyTranslation
  ) {
    self.session = session
    self.service = service
    self.paste = paste
    state = service.state.value
    menu = TranslationLanguageMenuState(service.state.value)
    receive(session.current.value)
  }

  func observeSelection() async {
    service.startPreferences()
    do {
      for try await value in session.current {
        guard !Task.isCancelled else { return }
        receive(value)
      }
    } catch { return }
  }

  func observeService() async {
    do {
      for try await value in service.state {
        guard !Task.isCancelled else { return }
        state = value
        menu.update(value)
        rebuild()
      }
    } catch { return }
  }

  func receive(_ value: TextSelectionTranslation?) {
    if current?.selection != value?.selection {
      expanded = false
      providerOpen = false
      menu.show(nil)
    }
    current = value
    rebuild()
  }

  private func rebuild() {
    panel = current.map { TranslationPanelModel($0, state: state, expanded: expanded) }
  }
  func openFull() {
    expanded = true
    rebuild()
  }
  func collapse() {
    expanded = false
    rebuild()
  }
  func close() {
    session.close()
    receive(nil)
  }
  func pageTapped() { close() }
  func pickFrom(_ tag: String?) { session.pickFrom(tag: tag) }
  func pickTo(_ tag: String?) { if let tag { session.pickTo(tag: tag) } }
  func copy() { if let text = panel?.result { paste(text) } }

  func pickProvider(_ provider: TranslationProvider) {
    providerOpen = false
    if provider == .DeepL && !state.deepL.hasKey {
      if let account = service.deepL { dialog = .init(account: account, hasKey: false) }
    } else {
      service.updatePreferences { preferences in preferences.copy { $0.provider = provider } }
    }
  }
}

@MainActor private func copyTranslation(_ text: String) {
  #if os(iOS)
    UIPasteboard.general.string = text
  #elseif os(macOS)
    let board = NSPasteboard.general
    board.clearContents()
    board.setString(text, forType: .string)
  #endif
}

public struct ReaderTranslationOverlay: View {
  private let session: TranslationSession
  private let service: TranslationService
  public init(session: TranslationSession, service: TranslationService) {
    self.session = session
    self.service = service
  }

  public var body: some View {
    ReaderTranslationBody(session: session, service: service)
      .id([ObjectIdentifier(service), ObjectIdentifier(session)])
  }
}

private struct ReaderTranslationBody: View {
  @State private var owner: ReaderTranslationOverlayState
  init(session: TranslationSession, service: TranslationService) {
    _owner = State(initialValue: .init(session: session, service: service))
  }

  var body: some View {
    GeometryReader { safe in
      if let panel = owner.panel {
        TranslationSurface(
          owner: owner, panel: panel, size: safe.size, origin: safe.frame(in: .global).origin,
          windowHeight: safe.size.height + safe.safeAreaInsets.top + safe.safeAreaInsets.bottom)
      }
    }
    .onAppear { owner.service.refreshInstalledLanguages() }
    .task { await owner.observeSelection() }
    .task { await owner.observeService() }
  }
}

struct TranslationSurface: View {
  @Bindable var owner: ReaderTranslationOverlayState
  let panel: TranslationPanelModel
  let size: CGSize
  let origin: CGPoint
  var windowHeight: CGFloat?
  @Environment(\.appTheme) private var theme
  private var phone: Bool { size.width < 600 && size.width < size.height }
  private var anchored: Bool { panel.asCard }

  var body: some View {
    ZStack {
      if anchored {
        AppAnchoredCard(
          anchor: panel.anchor(origin), onDismissRequest: owner.pageTapped,
          dismissOnOutsideTap: !panel.follows,
          clearance: panel.clearance
        ) {
          VStack(alignment: .leading, spacing: AppLayout.controlInset) {
            TranslationLanguageRow(owner: owner, panel: panel).layoutPriority(1)
            TranslationBodyLayout {
              scrollingIfNeeded { TranslationPhaseBody(owner: owner, panel: panel) }
            }
            if panel.showProvider { TranslationCardFooter(owner: owner, panel: panel).layoutPriority(1) }
          }
        }.deepLKeyDialog($owner.dialog).languageMenu(owner, panel)
      }
      sheet
    }.foregroundStyle(theme.colors[.onSurface].color)
  }

  private var backAction: (() -> Void)? {
    guard owner.expanded else { return nil }
    return { owner.collapse() }
  }

  private var sheet: some View {
    AppFloatingPanel(
      visible: !anchored, onDismissRequest: owner.pageTapped,
      windowHeight: phone ? windowHeight : nil,
      showsScrim: !panel.asCard || !panel.follows || owner.dialog != nil
    ) {
      // The key prompt and the language list inherit the sheet's dimming scope. Keep their
      // presenters outside ViewThatFits so the keyboard cannot swap them out while someone types.
      AppPanelHeader(TranslationCopy.Translation, onBack: backAction, onClose: owner.pageTapped)
        .deepLKeyDialog($owner.dialog).languageMenu(owner, panel)
      ViewThatFits(in: .vertical) {
        sheetBody.frame(maxWidth: .infinity, alignment: .leading)
        ScrollView { sheetBody.frame(maxWidth: .infinity, alignment: .leading) }.appSheetScrollContent()
      }
    }
  }

  @ViewBuilder private var sheetBody: some View {
    if phone {
      // Keep the footer reachable even when the source sentence, a quota message or
      // larger text exceeds the panel's height. Only the translation needs to scroll.
      VStack(alignment: .leading, spacing: AppLayout.controlInset) {
        scrollingIfNeeded {
          VStack(alignment: .leading, spacing: AppLayout.controlInset) {
            TranslationLanguageRow(owner: owner, panel: panel)
              .padding(.bottom, AppLayout.headingGap)
            TranslationPhaseBody(owner: owner, panel: panel, inSheet: true)
          }
        }
        if panel.showProvider { TranslationSheetFooter(owner: owner, panel: panel) }
      }.padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.controlInset)
        .frame(maxHeight: TranslationPanelModel.sheetBodyHeight(size, windowHeight: windowHeight), alignment: .top)
    } else {
      VStack(spacing: .zero) {
        scrollingIfNeeded {
          VStack(alignment: .leading, spacing: AppLayout.controlInset) {
            TranslationLanguageRow(owner: owner, panel: panel)
              .padding(.bottom, AppLayout.headingGap)
            TranslationPhaseBody(owner: owner, panel: panel, inSheet: true)
          }.padding(.horizontal, AppLayout.inset)
        }.frame(maxHeight: .infinity, alignment: .top)
        TranslationSheetFooter(owner: owner, panel: panel).padding(AppLayout.inset)
      }.frame(height: TranslationPanelModel.sheetBodyHeight(size))
    }
  }

  private func scrollingIfNeeded<Body: View>(@ViewBuilder content: () -> Body) -> some View {
    ViewThatFits(in: .vertical) {
      content().fixedSize(horizontal: false, vertical: true)
      ScrollView { content() }.appSheetScrollContent()
    }
  }
}

extension View {
  @MainActor fileprivate func languageMenu(
    _ owner: ReaderTranslationOverlayState, _ panel: TranslationPanelModel
  ) -> some View {
    let from = owner.menu.shown == .from
    return translationLanguageMenu(
      owner.menu, title: from ? TranslationCopy.TranslateFrom : TranslationCopy.TranslateInto,
      selected: from ? panel.from : panel.to, onPick: from ? owner.pickFrom : owner.pickTo)
  }
}

/// Ask for the natural height first. A flexible ScrollView would otherwise
/// make a one-word card as tall as the longest passage.
private struct TranslationBodyLayout: Layout {
  static let cardBodyMaxHeight: CGFloat = 320

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    guard let body = subviews.first else { return .zero }
    let natural = body.sizeThatFits(.init(width: proposal.width, height: nil))
    return CGSize(
      width: proposal.width ?? natural.width,
      height: min(natural.height, Self.cardBodyMaxHeight, proposal.height ?? .infinity))
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    subviews.first?.place(at: bounds.origin, proposal: .init(bounds.size))
  }
}
