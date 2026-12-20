import SwiftUI

/// The engraved face is smaller than the iPhone's 48pt target. Adjacent targets
/// therefore meet at their edges, leaving seven visible points between discs.
package struct LoopReadingControl: ViewModifier {
    @Environment(\.loopColors) private var colors
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.loopOverReadingArt) private var overArt
    @Environment(\.appTheme) private var theme
    let size: CGFloat
    let active: Bool

    package func body(content: Content) -> some View {
        let strong = colors.highContrast || contrast == .increased
        let face = active ? theme.colors.primaryContainer.color : overArt ? Color.white : colors.surfaceContainer
        content.modifier(AppForegroundColor(color: active ? theme.colors.onPrimaryContainer.color : nil))
            .background {
                Circle().fill(
                    !active && overArt && !strong && !opaque
                    ? AnyShapeStyle(LinearGradient(colors: [.white.opacity(0.29), .white.opacity(0.13)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing))
                    : AnyShapeStyle(face))
                    .overlay {
                        if strong {
                            Circle().strokeBorder(overArt ? LoopLight.ink : colors.onBackground, lineWidth: 1)
                        } else if !active && overArt && !opaque {
                            Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.08)],
                                                                 startPoint: .top, endPoint: .bottom), lineWidth: 1)
                        }
                    }
                    .frame(width: size, height: size)
                    .allowsHitTesting(false)
            }
    }
}

extension EnvironmentValues {
    @Entry package var loopOverReadingArt = false
    @Entry var loopMastButton = false
}

extension AppIcons {
    var loopKey: String? {
        switch self {
        case .HideShelves: "hideShelves"
        case .ShowShelves: "showShelves"
        case .HidePane: "hidePane"
        case .ShowPane: "showPane"
        case .Search: "search"
        case .MoreHoriz, .MoreVert: "more"
        case .Close, .Clear: "close"
        case .ArrowBack: "prev"
        case .ArrowForward: "next"
        case .KeyboardArrowLeft, .NavigateBefore: "left"
        case .KeyboardArrowRight, .NavigateNext: "right"
        case .KeyboardArrowDown: "down"
        case .Check: "check"
        case .Download: "download"
        case .SwapVert: "sequenceY"
        case .FilterList, .Tune: "refineY"
        case .MenuBook: "book"
        case .Add: "plus"
        case .Refresh: "syncY"
        case .ViewList: "list"
        case .GridView: "grid"
        case .VisibilityOff: "hiddenY"
        case .Visibility: "eyeY"
        default: nil
        }
    }
}

struct LoopControlGlyph: View {
    let icon: AppIcons
    let size: CGFloat
    @Environment(\.loopMastButton) private var mast
    var body: some View {
        if let key = icon.loopKey {
            let width = mast ? (key == "download" ? 20.0 : 23.0) : size
            LoopGlyph(key, size: width, stroke: key == "more" ? 3.4 : mast ? 1.85 : 1.75)
        } else {
            AppIcon(icon, size: size)
        }
    }
}
