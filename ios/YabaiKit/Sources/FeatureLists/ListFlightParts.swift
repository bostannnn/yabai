import CoreModel
import SwiftUI
import YabaiUI

/// The content is a stable input. Only this modifier reads the animated value,
/// including during a drag. Neither scroll view observes it.
struct FlightPart: ViewModifier {
  enum Role {
    case page, field(height: CGFloat, top: CGFloat = 0), flyers, sheet, beside, rest, words, folder(ListFolderKey), cover(ListFlightCover, finished: Bool), name
  }
  let role: Role
  @Environment(\.listFlight) private var flight

  init(_ role: Role) { self.role = role }

  func body(content: Content) -> some View {
    content.modifier(Pose(role: role, plan: flight?.plan, progress: value))
  }

  private var value: CGFloat {
    guard let flight, flight.isFlying else { return 1 }
    switch role {
    case .page: break
    case .folder(let key):
      guard flight.plan?.origin == key else { return 0 }
    default:
      guard flight.plan != nil else { return 1 }
    }
    return flight.progress
  }

  private struct Pose: ViewModifier, Animatable {
    let role: Role
    let plan: ListFlightPlan?
    var progress: CGFloat
    @Environment(\.loopColors) private var colors
    @Environment(\.listFlight) private var flight
    nonisolated var animatableData: CGFloat {
      get { progress }
      set { progress = newValue }
    }

    @ViewBuilder func body(content: Content) -> some View {
      let p = min(1, max(0, progress))
      let transfer = Double(ListFlightPose.ramp(p, 0, ListFlightPose.handover))
      switch role {
      case .page, .flyers:
        let flyers = if case .flyers = role { true } else { false }
        content.clipShape(Window(folder: plan?.folder, progress: p, flyers: flyers))
          // Fades as one picture. Layer by layer the page's own paper shows through its colour.
          .compositingGroup()
          .opacity(plan == nil ? Double(ListFlightPose.ramp(p, 0, 1)) : transfer)
          .onChange(of: p) { [move = flight?.spring] _, value in
            if !flyers { flight?.presented(value, during: move) }
          }
      case .field(let height, let top):
        // The colour grows with its window, so the folder doesn't go dark as it leaves the drawer.
        let page = CGRect(x: 0, y: 0, width: flight?.bounds.width ?? 0, height: top + height)
        let at = ListFlightPose.field(from: plan?.folder, to: page, clock: top, p)
        content.scaleEffect(x: at.width / max(1, page.width), y: at.height / max(1, height), anchor: .topLeading)
          .offset(x: at.minX, y: at.minY - top)
      case .folder(let key):
        // Solid until the window over it is: two halves let the pale drawer through.
        content.opacity(plan?.origin == key && transfer >= 1 ? 0 : 1)
      case .sheet:
        content.offset(y: (plan?.sheetTravel ?? 0) * ListFlightPose.sheetBelow(p))
      case .beside:
        content.offset(x: (plan?.sheetTravel ?? 0) * ListFlightPose.sheetBelow(p))
      case .rest:
        content.opacity(Double(ListFlightPose.rest(p)))
      case .words:
        // They travel with the name above them, so it never lies on them.
        content.opacity(Double(ListFlightPose.rest(p)))
          .offset(y: plan.map { ListFlightPose.nameTop($0, p) - ($0.name?.to.minY ?? 0) } ?? 0)
      case .cover(let cover, let finished):
        let at = ListFlightPose.cover(cover, p)
        let shade = CGFloat(AppListFolderDefaults.shade(cover.index))
        content.overlay {
          if !colors.highContrast {
            RoundedRectangle(cornerRadius: FlightPart.jacketRadius)
              .fill(AppBookType.coverShadow.opacity(Double(ListFlightPose.shade(cover.index, p, shade, to: cover.shade))))
          }
        }
        .opacity(finished ? 1 - 0.3 * Double(ListFlightPose.rest(p)) : 1)
        .scaleEffect(at.width / max(1, cover.to.width), anchor: .topLeading)
        .offset(x: at.minX, y: at.minY)
      case .name:
        if let plan, let name = plan.name {
          let share = ListFlightPose.name(p)
          let at = ListFlightPose.between(name.from, name.to, share)
          content.scaleEffect(plan.nameScale + (1 - plan.nameScale) * share, anchor: .topLeading)
            .offset(x: at.minX, y: ListFlightPose.nameTop(plan, p))
        }
      }
    }
  }

  private static let jacketRadius: CGFloat = 5

  struct Window: Shape {
    let folder: CGRect?
    let progress: CGFloat
    let flyers: Bool

    func path(in rect: CGRect) -> Path {
      guard let folder else { return Path(rect) }
      var window = ListFlightPose.between(folder, rect, progress)
      if flyers {
        window.origin.y -= ListFlightPose.aboveFolder
        window.size.height += ListFlightPose.aboveFolder
      }
      return Path(roundedRect: window, cornerRadius: ListFlightPose.corner(progress))
    }
  }
}

/// The drawer's top line. iOS keeps announcing the buttons of an inset that is only hidden from accessibility,
/// so once a page has landed on them they leave, and their room stays.
package struct HiddenUnderPage: ViewModifier {
  @Environment(\.listFlight) private var flight
  package init() {}

  @ViewBuilder package func body(content: Content) -> some View {
    if let flight, flight.shown != nil, !flight.isFlying { content.hidden() } else { content }
  }
}

struct FlightName: ViewModifier {
  @Environment(\.listFlight) private var flight
  @Environment(\.listPagePlaces) private var places
  @AccessibilityFocusState private var focused: Bool
  func body(content: Content) -> some View {
    let space = flight?.space
    content
      .accessibilityFocused($focused)
      .onChange(of: flight?.focus, initial: true) { _, value in focused = value == .name }
      .onGeometryChange(for: CGRect.self) { proxy in
        space.map { proxy.frame(in: .named($0)) } ?? .zero
      } action: { frame in
        places?.name = frame
        flight?.layoutChanged()
      }
      .opacity(flight?.plan == nil ? 1 : 0)
  }
}

struct FlightTarget: ViewModifier {
  let id: String?
  @Environment(\.listFlight) private var flight
  @Environment(\.listPagePlaces) private var places

  @ViewBuilder func body(content: Content) -> some View {
    if let id { target(content, id: id) } else { content }
  }

  private func target(_ content: Content, id: String) -> some View {
    let space = flight?.space
    return content.onGeometryChange(for: CGRect.self) { proxy in
      space.map { proxy.frame(in: .named($0)) } ?? .zero
    } action: { frame in
      if flight?.plan == nil { places?.covers[textKey(id)] = frame }
    }
    .onDisappear {
      // Moving the sheet temporarily evicts lazy cells. Their untransformed
      // frames remain valid until the next real layout or filter change.
      if flight?.plan == nil { places?.covers[textKey(id)] = nil }
    }
    .opacity(flight?.hidesCover(id) == true ? 0 : 1)
  }
}

struct FlightSheet: ViewModifier {
  @Environment(\.listFlight) private var flight
  @Environment(\.listPagePlaces) private var places
  func body(content: Content) -> some View {
    let space = flight?.space
    content.modifier(FlightPart(.sheet))
      .onGeometryChange(for: CGFloat.self) { proxy in
        space.map { proxy.frame(in: .named($0)).minY } ?? 0
      } action: { y in
        places?.sheetTop = y
        flight?.layoutChanged()
      }
  }
}

struct FlightOrigin: ViewModifier {
  let key: ListFolderKey
  let size: AppListFolderSize
  let ids: [String]
  var viewport: UUID?
  var line = 0
  var count = 1
  var slides = false
  var sinks = false
  @Environment(\.listFlight) private var flight
  @AccessibilityFocusState private var focused: Bool

  func body(content: Content) -> some View {
    let space = flight?.space
    let viewport = viewport, line = line, count = count, size = size, slides = slides, sinks = sinks
    content
      .modifier(FlightPart(.folder(key)))
      .accessibilityFocused($focused)
      .onChange(of: flight?.focus) { _, value in focused = value == .folder(key) }
      .onGeometryChange(for: ListFolderPlace?.self) { proxy in
        guard let space else { return nil }
        return ListFolderPlace(slot: proxy.frame(in: .named(space)),
          viewportY: viewport.map { proxy.frame(in: .named($0)).minY } ?? 0,
          line: line, count: count, slides: slides, sinks: sinks, size: size)
      } action: { place in flight?.folders[key] = place }
      .onChange(of: ids.map(textKey), initial: true) { _, _ in flight?.reportBooks(ids, for: key) }
      .onDisappear {
        flight?.folders[key] = nil
        flight?.reportBooks(nil, for: key)
      }
  }
}
