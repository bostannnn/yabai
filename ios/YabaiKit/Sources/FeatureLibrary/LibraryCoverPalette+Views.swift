import CoreModel
import Observation
import SwiftUI
import YabaiUI

private struct LibraryCoverPalettesKey: EnvironmentKey {
  static let defaultValue: LibraryCoverPalettes? = nil
}
extension EnvironmentValues {
  public var libraryCoverPalettes: LibraryCoverPalettes? {
    get { self[LibraryCoverPalettesKey.self] }
    set { self[LibraryCoverPalettesKey.self] = newValue }
  }
}
/// The host shares the palette cache. Its in-memory result is available before the first task pass.
@MainActor @Observable public final class LibraryCoverColorsState {
  public private(set) var swatches: AppCoverSwatches?
  @ObservationIgnored private var pass = 0
  public init(imageURL: String? = nil, palettes: LibraryCoverPalettes? = nil) {
    swatches = palettes?.inMemory(imageURL)
  }
  public func colors(dark: Bool, primary: AppRGBA, onPrimary: AppRGBA) -> AppCoverColors? {
    swatches.map {
      appCoverColors($0, dark: dark, fallbackAccent: primary, fallbackOnAccent: onPrimary)
    }
  }
  public func load(imageURL: String?, palettes: LibraryCoverPalettes?) async throws {
    pass += 1
    let ticket = pass
    swatches = palettes?.inMemory(imageURL)
    guard let imageURL = nonblank(imageURL), let palettes else {
      swatches = nil
      return
    }
    let next = await palettes.swatches(imageURL)
    try Task.checkCancellation()
    if ticket == pass { swatches = next }
  }
}

/// SwiftUI interpolates all eight colors in the content using the kit's effects spring.
/// This is the view-transaction counterpart of Compose's animateCoverColors value.
public struct LibraryAnimatedCoverColors<Content: View>: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let target: AppCoverColors
  let content: (AppCoverColors) -> Content
  public init(target: AppCoverColors, @ViewBuilder content: @escaping (AppCoverColors) -> Content) {
    self.target = target
    self.content = content
  }
  public var body: some View {
    content(target).animation(reduceMotion ? nil : AppMotion.effects, value: target)
  }
}
private struct LibraryCoverTint: ViewModifier {
  let colors: AppCoverColors
  func body(content: Content) -> some View {
    content.background {
      GeometryReader { geometry in
        colors.tintStart.color.overlay {
          RadialGradient(
            colors: [colors.tintEnd.color, colors.tintEnd.color.opacity(0)],
            center: .bottomTrailing,
            startRadius: 0,
            endRadius: max(geometry.size.width, geometry.size.height) * LibraryCoverTintReach)
        }
      }
    }
  }
}
private let LibraryCoverTintReach: CGFloat = 0.95
extension View {
  public func libraryCoverTint(colors: AppCoverColors) -> some View {
    modifier(LibraryCoverTint(colors: colors))
  }
}
