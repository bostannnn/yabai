import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

/// The page outlives the route during Back. The drawer, including its native
/// scroll view, has the same SwiftUI identity for the whole visit.
package struct ListFlightStage<Drawer: View, Page: View>: View {
  let flight: ListFlight
  let open: UserListPageState?
  let art: ListFolderArt
  let backEnabled: Bool
  let back: () -> Void
  let drawer: Drawer
  let page: (UserListPageState) -> Page
  var still: CGFloat?
  @Environment(\.accessibilityReduceMotion) private var reduced

  package init(flight: ListFlight, open: UserListPageState?, art: ListFolderArt, backEnabled: Bool,
               back: @escaping () -> Void, @ViewBuilder drawer: () -> Drawer,
               @ViewBuilder page: @escaping (UserListPageState) -> Page) {
    self.flight = flight
    self.open = open
    self.art = art
    self.backEnabled = backEnabled
    self.back = back
    self.drawer = drawer()
    self.page = page
  }

  private var selecting: Bool { open?.selection != nil }

  package var body: some View {
    GeometryReader { proxy in
      layers(proxy.safeAreaInsets)
        .coordinateSpace(name: flight.space)
        .onChange(of: proxy.safeAreaInsets.top, initial: true) { _, top in flight.clock = top / 2 }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
          flight.bounds = CGRect(origin: .zero, size: size)
        }
        .ignoresSafeArea(.container)
    }
    // Only the search field takes the keyboard, and a drag on the results puts it away. A page that made room for it
    // would lay its folders out again, and a page opened while the keyboard leaves would keep that room.
    .ignoresSafeArea(.keyboard, edges: .bottom)
    .environment(\.listFlight, flight)
    .appInteractiveBack(enabled: backEnabled, onChange: { share, _ in
      if !selecting { flight.swipe(share, reduced: reduced) }
    }, onEnd: { commit, velocity in
      // The swipe ends selecting first and leaves the page where it is.
      if selecting { if commit { back() } } else { flight.release(commit: commit, velocity: velocity, reduced: reduced, back: back) }
    })
    .onAppear { flight.settle(open) }
    .onDisappear { flight.settle(open) }
    .onChange(of: open.map(ObjectIdentifier.init)) { _, _ in flight.request(open, reduced: reduced) }
    .onChange(of: reduced) { _, value in if value { flight.settle(open) } }
    .task(latest: flight.ready) {
      guard flight.ready else { return }
      // Let the remaining geometry callbacks from this layout drain first.
      await Task.yield()
      if !Task.isCancelled { flight.measured() }
    }
    .task(latest: flight.spring) {
      guard let move = flight.spring else { return }
      await Task.yield()
      guard !Task.isCancelled else { return }
      if let still { flight.standStill(at: still) } else { flight.animate(move) }
    }
  }

  private func layers(_ insets: EdgeInsets) -> some View {
    let covered = flight.shown != nil
    let closing = open == nil && flight.isFlying
    return ZStack(alignment: .topLeading) {
      drawer.accessibilityHidden(covered).allowsHitTesting(!covered || closing)
        .padding(insets)
      if let shown = flight.shown {
        page(shown)
          .environment(\.listPagePlaces, flight.page)
          .environment(\.listPageInsets, insets)
          .id(textKey(shown.list.id))
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .modifier(FlightPart(.page))
          .allowsHitTesting(!flight.isFlying)
          .accessibilityHidden(flight.isFlying)
        FlightOverlay(flight: flight, art: art)
        // Back is active before the window reaches the bar. No other page
        // controls can be triggered until the landing.
        if flight.isFlying && !closing && backEnabled {
          AppCoverButton("Back", action: back) {
            Rectangle().opacity(0).frame(width: AppLayout.iconTouchSize, height: LoopListPageStyle.barHeight)
          }.padding(.leading, AppLayout.controlInset).padding(insets)
        }
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
}

extension ListFlightPlan {
  func nameInk(_ colors: LoopColors) -> Color {
    empty ? colors.onBackground : colors.coverInk
  }
}

// Dropping the plan invalidates the overlay without rebuilding the page and drawer.
private struct FlightOverlay: View {
  let flight: ListFlight
  let art: ListFolderArt

  var body: some View {
    if let plan = flight.plan {
      FlightFlyers(plan: plan, art: art, images: flight.images[plan.origin])
        .modifier(FlightPart(.flyers)).allowsHitTesting(false).accessibilityHidden(true)
    }
  }
}

private struct FlightFlyers: View {
  let plan: ListFlightPlan
  let art: ListFolderArt
  let images: ListFolderImages?
  @Environment(\.loopColors) private var colors
  @Environment(\.dynamicTypeSize) private var type

  var body: some View {
    ZStack(alignment: .topLeading) {
      ForEach(plan.covers.reversed(), id: \.index) { cover in
        FlightJacket(item: cover.item, art: art, loaded: images?.image(index: cover.index, id: cover.itemID),
                     marked: cover.number != nil || cover.finished, inPile: cover.pileIndex != nil)
          .frame(width: cover.to.width, height: cover.to.height)
          .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover))
          .modifier(ListBookMarks(number: cover.number, selection: nil, finished: cover.finished))
          .modifier(FlightPart(.cover(cover, finished: cover.finished)))
      }
      if let name = plan.name {
        Text(plan.title).loopText(LoopListPageStyle.name)
          .lineLimit(type.isAccessibilitySize ? nil : 3)
          .foregroundStyle(plan.nameInk(colors))
          .frame(width: name.to.width, alignment: .leading)
          .modifier(FlightPart(.name))
      }
    }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .appDynamicType()
  }
}

/// Read the same decoded ShelfRow pixels as the folder. A flight must never
/// enqueue another visibility request or start an image download.
private struct FlightJacket: View {
  let item: ReadableItem
  let art: ListFolderArt
  let loaded: CGImage?
  let marked: Bool
  let inPile: Bool
  @Environment(\.libraryCoverImageLoader) private var loader
  @Environment(\.displayScale) private var scale

  var body: some View {
    let comic = item.kind == .COMIC
    Group {
      if let image = loaded ?? cached {
        GeometryReader { proxy in
          Image(decorative: image, scale: 1).resizable().scaledToFill()
            .frame(width: proxy.size.width, height: proxy.size.height).clipped()
        }
      } else {
        LibraryCoverPlaceholder(item: item, reserveTopBadge: marked)
      }
    }
    .coverSpine(comic: comic)
    .modifier(LoopJacketMarks(comic: comic, downloaded: false, finished: false, rating: nil, selection: nil))
  }

  private var cached: CGImage? {
    let variants: [LibraryCoverImageVariant] = inPile ? [.GridLarge, ListFolderArt.variant, .Grid] : [ListFolderArt.variant, .Grid]
    for variant in variants {
      if let url = art.tones(item, variant),
         let image = loader.cachedImage(.init(imageURL: url, variant: variant, density: Float(scale))) {
        return image
      }
    }
    return nil
  }
}
