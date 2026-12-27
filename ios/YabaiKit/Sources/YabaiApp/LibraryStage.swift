import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

/// The order here is paint order, independent of the order of the sources in the menu.
@MainActor @Observable final class LibraryStage {
  private(set) var pages: [LibraryPush] = []
  private(set) var shown: LibraryPush?
  private(set) var turn = 0
  @ObservationIgnored private var rail: [SourceType] = []
  @ObservationIgnored private var remaining = 0
  @ObservationIgnored private var waiting = false
  @ObservationIgnored var reduceMotion = false

  func page(for source: SourceType) -> LibraryPush? {
    pages.first { $0.source == source }
  }

  func show(_ screen: LibraryScreenState, order: [SourceType], animated: Bool) {
    guard shown?.source != screen.input.source else {
      if !animated { finish() }
      return
    }
    let next = page(for: screen.input.source) ?? LibraryPush(screen: screen)
    let previous = shown
    shown = next
    next.screen.isLeaving = false
    previous?.screen.isLeaving = true
    guard animated, let previous else {
      settle()
      return
    }
    rail = SourceType.allCases.inRailOrder(order)
    if !pages.contains(where: { $0 === next }) {
      next.base = false
      next.side = reduceMotion ? 0 : side(next, relativeTo: previous)
      next.ground = 0
      next.paper = 0
      pages.append(next)
    }
    for page in pages { page.reduced = reduceMotion }
    remaining = 0
    waiting = true
    turn &+= 1
  }

  private func side(_ page: LibraryPush, relativeTo other: LibraryPush) -> CGFloat {
    guard page !== other else { return 0 }
    let index = rail.firstIndex(of: page.source) ?? rail.endIndex
    return index < (rail.firstIndex(of: other.source) ?? rail.endIndex) ? -1 : 1
  }

  /// Called after SwiftUI has installed the new page at its starting offset.
  func move(_ ticket: Int) {
    guard waiting, ticket == turn, let shown else { return }
    waiting = false
    let out = Double(AppMotion.screenFadeOutMillis) / 1000
    let into = Double(AppMotion.screenFadeInMillis) / 1000
    let fade = Animation.linear(duration: out + into)
    remaining = 3
    animate(reduceMotion ? fade : AppMotion.libraryPush, ticket) {
      for page in pages {
        page.side = reduceMotion ? 0 : side(page, relativeTo: shown)
        page.ground = page.base || page === shown ? 1 : 0
      }
    }
    animate(reduceMotion ? fade : .linear(duration: out), ticket) {
      for page in pages where page !== shown {
        if page.base { page.content = 0 } else { page.paper = 0 }
      }
    }
    animate(reduceMotion ? fade : .timingCurve(0, 0, 0.2, 1, duration: into).delay(out), ticket) {
      if shown.base { shown.content = 1 } else { shown.paper = 1 }
    }
  }

  private func animate(_ animation: Animation, _ ticket: Int, changes: () -> Void) {
    withAnimation(animation, completionCriteria: .removed, changes) { [weak self] in
      Task { @MainActor in self?.completed(ticket) }
    }
  }

  func completed(_ ticket: Int) {
    guard ticket == turn, remaining > 0 else { return }
    remaining -= 1
    if remaining == 0 { settle() }
  }

  func finish() {
    if pages.count > 1 { settle() }
  }

  func clear() {
    shown?.screen.isLeaving = true
    shown = nil
    settle()
  }

  private func settle() {
    turn &+= 1
    waiting = false
    remaining = 0
    guard let shown else { pages = []; return }
    var transaction = Transaction(animation: nil)
    transaction.disablesAnimations = true
    withTransaction(transaction) {
      shown.base = true
      shown.side = 0
      shown.ground = 1
      shown.paper = 1
      shown.content = 1
      pages = [shown]
    }
  }
}

struct LibraryStageView<Bar: View>: View {
  let stage: LibraryStage
  let slots: LibraryScreenSlots
  @ViewBuilder let bar: (LibraryScreenState, Bool) -> Bar
  @LibraryFoldFontScale private var fontScale
  @Environment(\.accessibilityReduceMotion) private var reduced
  @State private var barHeight = libraryFoldBar

  var body: some View {
    GeometryReader { proxy in
      let size = CGSize(width: proxy.size.width,
                        height: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom)
      let pane = !libraryListSlidesUp(size: size, fontScale: fontScale)
      ZStack(alignment: .top) {
        ZStack {
          ForEach(stage.pages) { page in
            LibraryPushGround(push: page, bar: barHeight)
          }
        }
        ForEach(stage.pages) { page in
          screen(page)
            .disabled(page !== stage.shown)
            .allowsHitTesting(page === stage.shown)
            .accessibilityHidden(page !== stage.shown)
        }
        if let shown = stage.shown {
          bar(shown.screen, pane)
            .frame(minHeight: libraryFoldBar)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
    .onChange(of: reduced, initial: true) { _, value in
      if stage.reduceMotion != value { stage.finish() }
      stage.reduceMotion = value
    }
    .onChange(of: stage.turn, initial: true) { _, ticket in
      guard stage.pages.count > 1 else { return }
      DispatchQueue.main.async { stage.move(ticket) }
    }
    .onDisappear { stage.finish() }
    #if os(iOS)
    .toolbar(.hidden, for: .navigationBar)
    #endif
  }

  private func screen(_ page: LibraryPush) -> some View {
    var pageSlots = slots
    pageSlots.foldTools = nil
    pageSlots.push = page
    pageSlots.barHeight = barHeight
    pageSlots.otherFolds = stage.pages.compactMap { $0 === page ? nil : $0.screen.input.foldPage?.fold }
    return LibraryScreen(state: page.screen, slots: pageSlots)
  }
}
