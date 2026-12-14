import SwiftUI
import CoreText

private struct AppThemeKey: EnvironmentKey {
    static let defaultValue = DesignTokens.graphite
}
public extension EnvironmentValues {
    var appTheme: AppTheme {
        get { self[AppThemeKey.self] }
        set { self[AppThemeKey.self] = newValue }
    }
}
public extension View {
    func appTheme(_ theme: AppTheme) -> some View {
        environment(\.appTheme, theme).environment(\.colorScheme, theme.isDark ? .dark : .light).tint(theme.colors[.primary].color)
            .foregroundStyle(theme.colors[.onSurface].color)
    }
    func appTextStyle(_ style: AppTextStyle) -> some View {
        modifier(AppStyledText(style: style))
    }

    /// Opt in where the layout can reflow. Nested containers use the same system scale.
    func appDynamicType() -> some View { modifier(AppDynamicType()) }
}

extension EnvironmentValues {
    @Entry var appTypeScale: CGFloat = 1
}

private struct AppDynamicType: ViewModifier {
    @ScaledMetric(relativeTo: .body) private var bodySize: CGFloat = 17
    func body(content: Content) -> some View {
        content.environment(\.appTypeScale, bodySize / 17)
    }
}

private struct AppStyledText: ViewModifier {
    @Environment(\.appTypeScale) private var scale
    let style: AppTextStyle

    func body(content: Content) -> some View {
        // Keep the variable font's weight and scale baselines and tracking with its glyphs.
        let scaled = scale == 1 ? style : style.adjusted(size: style.size * scale, lineHeight: style.lineHeight * scale)
        content.font(scaled.font).lineHeight(.exact(points: scaled.lineHeight)).tracking(scaled.letterSpacing)
    }
}

public enum AppFonts {
    /// A static initializer is thread safe and executes exactly once for the process.
    private static let registration = registerFace("Manrope")
    private static let crimson = registerFace("CrimsonPro-Variable")
    private static func registerFace(_ resource: String) -> (success: Bool, name: String?) {
        guard let url = Bundle.module.url(forResource: resource, withExtension: "ttf"),
              let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let descriptor = descriptors.first,
              let name = CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute) as? String else { return (false, nil) }
        var error: Unmanaged<CFError>?
        let registered = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
        // Another module may already have registered this exact face.
        let available = (CTFontManagerCopyAvailablePostScriptNames() as? [String])?.contains(name) == true
        return (registered || available, name)
    }
    @discardableResult public static func register() -> Bool { registration.success }
    static var postScriptName: String? { registration.name }
    static func face(size: CGFloat, weight: Int, book: Bool = false) -> CTFont? {
        let registered = book ? crimson : registration
        guard registered.success, let name = registered.name else { return nil }
        // The bundled variable face is named Manrope-ExtraLight, not Manrope-Regular.
        // Set its wght axis explicitly rather than asking SwiftUI to synthesize a weight.
        let attributes: [String: Any] = [
            kCTFontNameAttribute as String: name,
            kCTFontVariationAttribute as String: [NSNumber(value: 0x77676874): NSNumber(value: weight)]
        ]
        let descriptor = CTFontDescriptorCreateWithAttributes(attributes as CFDictionary)
        return CTFontCreateWithFontDescriptor(descriptor, size, nil)
    }
}

public extension AppTextStyle {
    var letterSpacing: CGFloat { (letterSpacingEm ?? 0) * size }
    internal var loopBookFace: CTFont? {
        group == "Loop" && family == .book ? AppFonts.face(size: size, weight: weight, book: true) : nil
    }
    var font: Font {
        let weight: Font.Weight = switch self.weight {
        case ...300: .light
        case ...400: .regular
        case ...500: .medium
        case ...600: .semibold
        case ...700: .bold
        default: .heavy
        }
        if let face = loopBookFace { return Font(face) }
        if family == .book { return .system(size: size, weight: weight, design: .serif) }
        if let face = AppFonts.face(size: size, weight: self.weight) { return Font(face) }
        return .system(size: size, weight: weight)
    }
    func adjusted(size: CGFloat? = nil, lineHeight: CGFloat? = nil, weight: Int? = nil, family: AppFontFamily? = nil) -> AppTextStyle {
        AppTextStyle(size: size ?? self.size, lineHeight: lineHeight ?? self.lineHeight, weight: weight ?? self.weight,
                     letterSpacingEm: letterSpacingEm, family: family ?? self.family, group: group)
    }
}
public enum AppTypography {
    // Phone overrides in project/tokens.json usage prose and components/bundle.css; layout.md fixes Compact.
    public static let displayTitle = DesignTokens.Typography.displayTitle.adjusted(size: 32, lineHeight: 36)
    public static let periodTitle = DesignTokens.Typography.periodTitle.adjusted(size: 26, lineHeight: 32)
    public static let sectionHeading = DesignTokens.Typography.sectionHeading.adjusted(size: 18, lineHeight: 24)
    public static let sectionCount = DesignTokens.Typography.count.adjusted(size: 15, lineHeight: 20)
    public static let chip = DesignTokens.Typography.button.adjusted(weight: 600)
    // AppDialog.kt:369 uses SemiBold; ordinary buttons keep the generated Medium style.
    public static let dialogAction = DesignTokens.Typography.button.adjusted(weight: 600)
    // AppDialog/README.md and AppDialog.kt, title 24/28 SemiBold.
    public static let dialogTitle = DesignTokens.Typography.panelTitle.adjusted(size: 24, lineHeight: 28)
}

#Preview { KitPreview { Text("Manrope · 1,474").appTextStyle(AppTypography.displayTitle) } }

public extension AppTheme {
    /// Derived from the palette rather than a second catalog of theme IDs.
    var isDark: Bool { colors[.background].relativeLuminance < colors[.onBackground].relativeLuminance }
    // tokens.json scrim usage: dark 45%, light 32%.
    var dialogScrimAlpha: Double { isDark ? 0.45 : 0.32 }
}
private extension AppRGBA {
    var relativeLuminance: Double {
        func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}

/// Shared presentation values not represented as a runtime theme choice. Generated tokens
/// override the stale Android fallback's shelf padding/spacing; no second palette is kept here.
public struct UnifiedReaderPresentationTokens: Equatable, Hashable, Sendable {
    public let cardCornerRadius = DesignTokens.Radius.radiusContainer
    public let coverCornerRadius = DesignTokens.Radius.radiusCover
    public let controlCornerRadius = DesignTokens.Radius.radiusControl
    public let innerCornerRadius = DesignTokens.Radius.radiusInner
    public let chipCornerRadius = DesignTokens.Radius.radiusControl
    public let shelfCardHorizontalPadding = AppLayout.inset
    public let shelfCardVerticalPadding = AppLayout.inset
    public let shelfItemSpacing = AppLayout.gridGap
    public let searchHeight = AppSearchFieldDefaults.height
    public let accentRailWidth = AppLayout.accentRailWidth
    public let alphabetRailWidth = AppLayout.alphabetRailWidth
    public init() {}
}
