import CoreModel
import SwiftUI
import YabaiUI

@MainActor public protocol ReaderScreenFactory {
  associatedtype Content: View
  var id: String { get }
  var chrome: ReaderChrome { get }
  func supports(item: ReadableItem) -> Bool
  @ViewBuilder func content(
    item: ReadableItem, onBack: @escaping @MainActor () -> Void,
    navigationActions: ReaderNavigationActions
  ) -> Content
}
extension ReaderScreenFactory {
  public var id: String { String(reflecting: Self.self) }
  public func erasedContent(
    item: ReadableItem, onBack: @escaping @MainActor () -> Void,
    navigationActions: ReaderNavigationActions
  ) -> AnyView {
    AnyView(content(item: item, onBack: onBack, navigationActions: navigationActions))
  }
}
@MainActor public func readerFactoryIndex(item: ReadableItem, factories: [any ReaderScreenFactory])
  -> Int?
{
  factories.firstIndex { $0.supports(item: item) }
}
public struct ReaderHost: View {
  let item: ReadableItem
  let factories: [any ReaderScreenFactory]
  let onBack: @MainActor () -> Void
  let navigationActions: ReaderNavigationActions
  let coordinator: ReaderWorkCoordinator?
  let cover: ((ReadableItem) -> AnyView)?
  let downloadAgain: ReaderDownloadAgain?
  public init(
    item: ReadableItem, factories: [any ReaderScreenFactory],
    onBack: @escaping @MainActor () -> Void,
    navigationActions: ReaderNavigationActions = .init(),
    readerWorkCoordinator: ReaderWorkCoordinator? = nil,
    cover: ((ReadableItem) -> AnyView)? = nil, downloadAgain: ReaderDownloadAgain? = nil
  ) {
    self.item = item
    self.factories = factories
    self.onBack = onBack
    self.navigationActions = navigationActions
    coordinator = readerWorkCoordinator
    self.cover = cover
    self.downloadAgain = downloadAgain
  }
  public var body: some View {
    let factory = factories.first { $0.supports(item: item) }
    ReaderHostVisit(
      item: item, factory: factory, onBack: onBack, navigationActions: navigationActions,
      coordinator: coordinator, cover: cover, downloadAgain: downloadAgain
    )
    .id(VisitKey(item: item.id, factory: factory?.id))
  }
  private struct VisitKey: Hashable {
    let item: String
    let factory: String?
    static func == (lhs: Self, rhs: Self) -> Bool {
      textEquals(lhs.item, rhs.item) && lhs.factory.map(textKey) == rhs.factory.map(textKey)
    }
    func hash(into hasher: inout Hasher) {
      hasher.combine(textKey(item))
      hasher.combine(factory.map(textKey))
    }
  }
}
private struct ReaderHostVisit: View {
  let item: ReadableItem
  let factory: (any ReaderScreenFactory)?
  let onBack: @MainActor () -> Void
  let navigationActions: ReaderNavigationActions
  let coordinator: ReaderWorkCoordinator?
  let cover: ((ReadableItem) -> AnyView)?
  let downloadAgain: ReaderDownloadAgain?
  @State private var opening: ReaderOpeningState
  @State private var barsVisible = true
  @State private var sessionClose: ReaderSessionCloseAction?
  init(
    item: ReadableItem, factory: (any ReaderScreenFactory)?,
    onBack: @escaping @MainActor () -> Void,
    navigationActions: ReaderNavigationActions, coordinator: ReaderWorkCoordinator?,
    cover: ((ReadableItem) -> AnyView)?, downloadAgain: ReaderDownloadAgain?
  ) {
    self.item = item
    self.factory = factory
    self.onBack = onBack
    self.navigationActions = navigationActions
    self.coordinator = coordinator
    self.cover = cover
    self.downloadAgain = downloadAgain
    _opening = State(
      initialValue: ReaderOpeningState(
        initialStatus: factory == nil ? .Failed(.Unsupported(item.format)) : .Opening(.Opening)))
  }
  public var body: some View {
    var coordinated = navigationActions
    coordinated.readerWorkCoordinator = coordinator
    return ZStack {
      if let factory {
        if factory.chrome == .Standard {
          VStack(spacing: ReaderChromeDefaults.noGap) {
            ReaderTopBar(title: item.title, onBack: close)
            factory.erasedContent(item: item, onBack: onBack, navigationActions: coordinated)
          }
        } else {
          factory.erasedContent(item: item, onBack: onBack, navigationActions: coordinated)
        }
      }
      ReaderOpeningLayer(
        state: opening, item: item, cover: cover, downloadAgain: downloadAgain, onBack: close)
    }.environment(\.readerOpening, opening)
      .onPreferenceChange(ReaderBarsVisiblePreference.self) { barsVisible = $0 }
      .onPreferenceChange(ReaderSessionClosePreference.self) { sessionClose = $0 }
      .modifier(ReaderWorkEffect(item: item, coordinator: coordinator))
      .modifier(
        ReaderWindowEffect(
          isImmersive: factory?.chrome != .Standard,
          barsVisible: barsVisible || opening.status != .Open))
  }
  private func close() { if let sessionClose { sessionClose.lifecycle.close() } else { onBack() } }
}
private struct ReaderWorkEffect: ViewModifier {
  let item: ReadableItem
  let coordinator: ReaderWorkCoordinator?
  @State private var lease: ReaderWorkLease?
  func body(content: Content) -> some View {
    content.onAppear {
      if lease == nil { lease = coordinator?.beginReaderSession(itemId: item.id) }
    }
    .onDisappear {
      lease?.close()
      lease = nil
    }
  }
}
public struct ReaderWindowEffect: ViewModifier {
  let isImmersive: Bool
  let barsVisible: Bool
  public init(isImmersive: Bool, barsVisible: Bool) {
    self.isImmersive = isImmersive
    self.barsVisible = barsVisible
  }
  public func body(content: Content) -> some View {
    #if os(iOS)
      content.statusBarHidden(isImmersive && !barsVisible)
        .persistentSystemOverlays(.hidden).toolbar(.hidden, for: .navigationBar, .tabBar)
        .background(ReaderPopGestureGuard())
    #else
      content
    #endif
  }
}
#if os(iOS)
  import UIKit
  private struct ReaderPopGestureGuard: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> ReaderPopGuardController {
      ReaderPopGuardController()
    }
    func updateUIViewController(_ controller: ReaderPopGuardController, context: Context) {
      controller.install()
    }
    static func dismantleUIViewController(_ controller: ReaderPopGuardController, coordinator: ()) {
      controller.restore()
    }
  }
  private final class ReaderPopGuardController: UIViewController {
    private weak var contentGesture: UIGestureRecognizer?
    private var wasEnabled: Bool?
    override func viewDidAppear(_ animated: Bool) {
      super.viewDidAppear(animated)
      install()
    }
    override func didMove(toParent parent: UIViewController?) {
      super.didMove(toParent: parent)
      install()
    }
    override func viewWillDisappear(_ animated: Bool) {
      super.viewWillDisappear(animated)
      restore()
    }
    func install() {
      guard wasEnabled == nil,
        let gesture = navigationController?.interactiveContentPopGestureRecognizer
      else { return }
      contentGesture = gesture
      wasEnabled = gesture.isEnabled
      gesture.isEnabled = false
    }
    func restore() {
      if let wasEnabled { contentGesture?.isEnabled = wasEnabled }
      contentGesture = nil
      wasEnabled = nil
    }
  }
#endif
