// Generated, do not edit. Regenerate with: python3 -I ios/scripts/gen-tokens.py
// Source: docs/design/system/project/tokens.json

import Foundation

public enum AppThemeID: String, CaseIterable, Sendable {
    case graphite = "graphite"
    case paper = "paper"
    case highContrast = "high-contrast"
    case oled = "oled"
    case sepia = "sepia"
    case blueprint = "blueprint"
    case panelPop = "panel-pop"
    case detective = "detective"
    case terminal95 = "terminal-95"
    case crimsonCourt = "crimson-court"
    case vhsNight = "vhs-night"
}

public enum AppColorToken: String, CaseIterable, Sendable {
    case background = "background"
    case onBackground = "on-background"
    case surface = "surface"
    case onSurface = "on-surface"
    case surfaceContainerLowest = "surface-container-lowest"
    case surfaceContainerLow = "surface-container-low"
    case surfaceContainer = "surface-container"
    case surfaceContainerHigh = "surface-container-high"
    case surfaceContainerHighest = "surface-container-highest"
    case onSurfaceVariant = "on-surface-variant"
    case outline = "outline"
    case outlineVariant = "outline-variant"
    case primary = "primary"
    case onPrimary = "on-primary"
    case primaryContainer = "primary-container"
    case onPrimaryContainer = "on-primary-container"
    case secondary = "secondary"
    case onSecondary = "on-secondary"
    case secondaryContainer = "secondary-container"
    case onSecondaryContainer = "on-secondary-container"
    case tertiary = "tertiary"
    case onTertiary = "on-tertiary"
    case tertiaryContainer = "tertiary-container"
    case onTertiaryContainer = "on-tertiary-container"
    case error = "error"
    case onError = "on-error"
    case errorContainer = "error-container"
    case inverseSurface = "inverse-surface"
    case inverseOnSurface = "inverse-on-surface"
    case inversePrimary = "inverse-primary"
    case scrim = "scrim"
    case appBackground = "app-background"
    case surfaceRaised = "surface-raised"
    case surfaceCard = "surface-card"
    case surfaceOverlay = "surface-overlay"
    case surfaceSelected = "surface-selected"
    case onSurfaceSelected = "on-surface-selected"
    case labelAccent = "label-accent"
    case barEdge = "bar-edge"
}

public enum AppFontFamily: String, CaseIterable, Sendable {
    case sans = "sans"
    case book = "book"
}

extension AppFontFamily {
    public var cssStack: String {
        switch self {
        case .sans: "Manrope, system-ui, sans-serif"
        case .book: "\"Noto Serif\", Literata, Georgia, serif"
        }
    }
}

public struct AppColors: Equatable, Hashable, Sendable {
    /// Window and screen ground (semantic appBackground): the library grid, settings, journal, the
    /// rail, and the top bar's glass tint. Text on it is on-background or on-surface-variant.
    public let background: AppRGBA
    /// Text and icons drawn straight on background.
    public let onBackground: AppRGBA
    /// Side sheets (semantic surfaceBase). The top bar and rail sit on background, not on this.
    public let surface: AppRGBA
    /// Primary text and icons on every surface, panel, sheet and dialog.
    public let onSurface: AppRGBA
    /// Dark themes' reader canvas behind comic pages (readerCanvas). Not used for app chrome.
    public let surfaceContainerLowest: AppRGBA
    /// Track of the segmented row (AppSegmentedRow).
    public let surfaceContainerLow: AppRGBA
    /// Panels: settings groups, journal panels, the reading card's fallback (semantic
    /// surfaceRaised).
    public let surfaceContainer: AppRGBA
    /// Dialogs, menus and the search field's pill (semantic surfaceOverlay).
    public let surfaceContainerHigh: AppRGBA
    /// Tonal buttons, progress tracks, and a search field placed on a dialog.
    public let surfaceContainerHighest: AppRGBA
    /// Secondary text: supporting lines, counts, captions, sheet section labels.
    public let onSurfaceVariant: AppRGBA
    /// Borders that must be seen: outlined buttons, the open state of a panel's edge.
    public let outline: AppRGBA
    /// Hairlines: chip edges, row dividers (drawn at 60% in AppSettingsRowDivider).
    public let outlineVariant: AppRGBA
    /// The accent: filled buttons, switches, progress fill. One filled button per surface.
    public let primary: AppRGBA
    /// Text and icons on primary.
    public let onPrimary: AppRGBA
    /// Selected things (semantic surfaceSelected): the selected settings row, the rail's indicator,
    /// a selected segment and a selected chip.
    public let primaryContainer: AppRGBA
    /// Text and icons on primary-container (semantic onSurfaceSelected).
    public let onPrimaryContainer: AppRGBA
    /// The sync accent (semantic syncAccent): sync and progress state that needs a colour of its
    /// own beside primary. Never a second filled button.
    public let secondary: AppRGBA
    /// Text and icons on secondary (semantic onSyncAccent).
    public let onSecondary: AppRGBA
    /// The sync accent's quiet fill (semantic syncAccentContainer). The kit selects with primary-
    /// container, never with this.
    public let secondaryContainer: AppRGBA
    /// Text on secondary-container.
    public let onSecondaryContainer: AppRGBA
    /// The journal's second series (comics beside books) and its finished markers. Also the source
    /// accent (semantic sourceAccent).
    public let tertiary: AppRGBA
    /// Text and icons on tertiary (semantic onSourceAccent).
    public let onTertiary: AppRGBA
    /// The source accent's quiet fill (semantic sourceAccentContainer): a source's badge or mark.
    public let tertiaryContainer: AppRGBA
    /// Text and icons on tertiary-container (semantic onSourceAccentContainer).
    public let onTertiaryContainer: AppRGBA
    /// Destructive text and icons: Remove from library, errors in forms.
    public let error: AppRGBA
    /// Text on an error fill (the destructive filled button).
    public let onError: AppRGBA
    /// Background of an error notice.
    public let errorContainer: AppRGBA
    /// The snackbar (Updated to x.y.z).
    public let inverseSurface: AppRGBA
    /// Text on inverse-surface.
    public let inverseOnSurface: AppRGBA
    /// The snackbar's action (Undo, Retry): the accent that reads on inverse-surface, at least
    /// 4.5:1 there. primary does not.
    public let inversePrimary: AppRGBA
    /// Behind dialogs and side sheets: 45% in dark themes, 32% in light; light themes' reader
    /// canvas.
    public let scrim: AppRGBA
    /// Semantic alias the kit uses for the window.
    public let appBackground: AppRGBA
    /// Semantic alias: panels and settings groups.
    public let surfaceRaised: AppRGBA
    /// The reading card (semantic surfaceCard): background moved toward on-background just far
    /// enough to reach 1.2:1 against it, so the card reads as a card in every theme; where that
    /// would leave on-surface-variant under 4.5:1 on it (Detective File), it steps lighter instead.
    /// Computed, not picked (cardStepColor); a test holds every theme to it.
    public let surfaceCard: AppRGBA
    /// Semantic alias: menus, dialogs, sheets.
    public let surfaceOverlay: AppRGBA
    /// Semantic alias: the selected row or chip; the rail and drawer item in quiet themes
    /// (character themes fill those with primary).
    public let surfaceSelected: AppRGBA
    /// Semantic alias: text on a selected row.
    public let onSurfaceSelected: AppRGBA
    /// AppSectionHeading and AppGroupLabel. on-surface in quiet themes; a character theme's own
    /// accent. At least 4.5:1 on background and surface-container.
    public let labelAccent: AppRGBA
    /// The top bar's glass edge, 1 wide. Quiet themes: outline-variant at 28%. Character themes:
    /// their own.
    public let barEdge: AppRGBA

    public var all: [AppNamedToken<AppRGBA>] {
        [
            AppNamedToken(name: "background", value: background),
            AppNamedToken(name: "on-background", value: onBackground),
            AppNamedToken(name: "surface", value: surface),
            AppNamedToken(name: "on-surface", value: onSurface),
            AppNamedToken(name: "surface-container-lowest", value: surfaceContainerLowest),
            AppNamedToken(name: "surface-container-low", value: surfaceContainerLow),
            AppNamedToken(name: "surface-container", value: surfaceContainer),
            AppNamedToken(name: "surface-container-high", value: surfaceContainerHigh),
            AppNamedToken(name: "surface-container-highest", value: surfaceContainerHighest),
            AppNamedToken(name: "on-surface-variant", value: onSurfaceVariant),
            AppNamedToken(name: "outline", value: outline),
            AppNamedToken(name: "outline-variant", value: outlineVariant),
            AppNamedToken(name: "primary", value: primary),
            AppNamedToken(name: "on-primary", value: onPrimary),
            AppNamedToken(name: "primary-container", value: primaryContainer),
            AppNamedToken(name: "on-primary-container", value: onPrimaryContainer),
            AppNamedToken(name: "secondary", value: secondary),
            AppNamedToken(name: "on-secondary", value: onSecondary),
            AppNamedToken(name: "secondary-container", value: secondaryContainer),
            AppNamedToken(name: "on-secondary-container", value: onSecondaryContainer),
            AppNamedToken(name: "tertiary", value: tertiary),
            AppNamedToken(name: "on-tertiary", value: onTertiary),
            AppNamedToken(name: "tertiary-container", value: tertiaryContainer),
            AppNamedToken(name: "on-tertiary-container", value: onTertiaryContainer),
            AppNamedToken(name: "error", value: error),
            AppNamedToken(name: "on-error", value: onError),
            AppNamedToken(name: "error-container", value: errorContainer),
            AppNamedToken(name: "inverse-surface", value: inverseSurface),
            AppNamedToken(name: "inverse-on-surface", value: inverseOnSurface),
            AppNamedToken(name: "inverse-primary", value: inversePrimary),
            AppNamedToken(name: "scrim", value: scrim),
            AppNamedToken(name: "app-background", value: appBackground),
            AppNamedToken(name: "surface-raised", value: surfaceRaised),
            AppNamedToken(name: "surface-card", value: surfaceCard),
            AppNamedToken(name: "surface-overlay", value: surfaceOverlay),
            AppNamedToken(name: "surface-selected", value: surfaceSelected),
            AppNamedToken(name: "on-surface-selected", value: onSurfaceSelected),
            AppNamedToken(name: "label-accent", value: labelAccent),
            AppNamedToken(name: "bar-edge", value: barEdge),
        ]
    }

    public subscript(token: AppColorToken) -> AppRGBA {
        switch token {
        case .background: background
        case .onBackground: onBackground
        case .surface: surface
        case .onSurface: onSurface
        case .surfaceContainerLowest: surfaceContainerLowest
        case .surfaceContainerLow: surfaceContainerLow
        case .surfaceContainer: surfaceContainer
        case .surfaceContainerHigh: surfaceContainerHigh
        case .surfaceContainerHighest: surfaceContainerHighest
        case .onSurfaceVariant: onSurfaceVariant
        case .outline: outline
        case .outlineVariant: outlineVariant
        case .primary: primary
        case .onPrimary: onPrimary
        case .primaryContainer: primaryContainer
        case .onPrimaryContainer: onPrimaryContainer
        case .secondary: secondary
        case .onSecondary: onSecondary
        case .secondaryContainer: secondaryContainer
        case .onSecondaryContainer: onSecondaryContainer
        case .tertiary: tertiary
        case .onTertiary: onTertiary
        case .tertiaryContainer: tertiaryContainer
        case .onTertiaryContainer: onTertiaryContainer
        case .error: error
        case .onError: onError
        case .errorContainer: errorContainer
        case .inverseSurface: inverseSurface
        case .inverseOnSurface: inverseOnSurface
        case .inversePrimary: inversePrimary
        case .scrim: scrim
        case .appBackground: appBackground
        case .surfaceRaised: surfaceRaised
        case .surfaceCard: surfaceCard
        case .surfaceOverlay: surfaceOverlay
        case .surfaceSelected: surfaceSelected
        case .onSurfaceSelected: onSurfaceSelected
        case .labelAccent: labelAccent
        case .barEdge: barEdge
        }
    }
}

public struct AppTheme: Equatable, Hashable, Sendable {
    public let id: AppThemeID
    public let name: String
    public let kind: AppThemeKind
    public let colors: AppColors
    /// Drawn once on the screen ground and the rail, static, behind the content (AppBackground).
    /// dots: a dot of that radius every N; scanlines: lines of that width every N; grid: lines
    /// every N, both ways; grain: specks scattered over a tile. Never on panels, sheets, covers or
    /// the reader.
    public let groundPattern: AppGroundPattern
}

public enum DesignTokens {
    // Provenance for the independent source test, including prose and schema changes.
    static let sourceSHA256 = "cb6efbc291566fbfa4754f0dc970fa59e24771d9cb256ade0710cca6bcd5ea16"

    /// All source colour-section names, including the separately typed ground pattern.
    public static let colorTokenNames: [String] = [
        "background",
        "on-background",
        "surface",
        "on-surface",
        "surface-container-lowest",
        "surface-container-low",
        "surface-container",
        "surface-container-high",
        "surface-container-highest",
        "on-surface-variant",
        "outline",
        "outline-variant",
        "primary",
        "on-primary",
        "primary-container",
        "on-primary-container",
        "secondary",
        "on-secondary",
        "secondary-container",
        "on-secondary-container",
        "tertiary",
        "on-tertiary",
        "tertiary-container",
        "on-tertiary-container",
        "error",
        "on-error",
        "error-container",
        "inverse-surface",
        "inverse-on-surface",
        "inverse-primary",
        "scrim",
        "app-background",
        "surface-raised",
        "surface-card",
        "surface-overlay",
        "surface-selected",
        "on-surface-selected",
        "label-accent",
        "bar-edge",
        "ground-pattern",
    ]

    public static let graphite = AppTheme(
        id: .graphite, name: "Graphite", kind: .quiet,
        colors: AppColors(
            background: AppRGBA(
                red: 0.06274509803921569,
                green: 0.07058823529411765,
                blue: 0.0784313725490196,
                alpha: 1.0
            ),
            onBackground: AppRGBA(
                red: 0.9058823529411765,
                green: 0.9176470588235294,
                blue: 0.9333333333333333,
                alpha: 1.0
            ),
            surface: AppRGBA(
                red: 0.09019607843137255,
                green: 0.10196078431372549,
                blue: 0.11372549019607843,
                alpha: 1.0
            ),
            onSurface: AppRGBA(
                red: 0.9058823529411765,
                green: 0.9176470588235294,
                blue: 0.9333333333333333,
                alpha: 1.0
            ),
            surfaceContainerLowest: AppRGBA(
                red: 0.043137254901960784,
                green: 0.050980392156862744,
                blue: 0.058823529411764705,
                alpha: 1.0
            ),
            surfaceContainerLow: AppRGBA(
                red: 0.11372549019607843,
                green: 0.12941176470588237,
                blue: 0.1450980392156863,
                alpha: 1.0
            ),
            surfaceContainer: AppRGBA(
                red: 0.1450980392156863,
                green: 0.16470588235294117,
                blue: 0.1843137254901961,
                alpha: 1.0
            ),
            surfaceContainerHigh: AppRGBA(
                red: 0.18823529411764706,
                green: 0.21176470588235294,
                blue: 0.23529411764705882,
                alpha: 1.0
            ),
            surfaceContainerHighest: AppRGBA(
                red: 0.23529411764705882,
                green: 0.2627450980392157,
                blue: 0.2901960784313726,
                alpha: 1.0
            ),
            onSurfaceVariant: AppRGBA(
                red: 0.7843137254901961,
                green: 0.8156862745098039,
                blue: 0.8470588235294118,
                alpha: 1.0
            ),
            outline: AppRGBA(
                red: 0.596078431372549,
                green: 0.6352941176470588,
                blue: 0.6784313725490196,
                alpha: 1.0
            ),
            outlineVariant: AppRGBA(
                red: 0.3058823529411765,
                green: 0.33725490196078434,
                blue: 0.3764705882352941,
                alpha: 1.0
            ),
            primary: AppRGBA(
                red: 0.788235294117647,
                green: 0.7137254901960784,
                blue: 1.0,
                alpha: 1.0
            ),
            onPrimary: AppRGBA(
                red: 0.12941176470588237,
                green: 0.08627450980392157,
                blue: 0.21176470588235294,
                alpha: 1.0
            ),
            primaryContainer: AppRGBA(
                red: 0.2235294117647059,
                green: 0.21176470588235294,
                blue: 0.27450980392156865,
                alpha: 1.0
            ),
            onPrimaryContainer: AppRGBA(
                red: 0.9137254901960784,
                green: 0.8823529411764706,
                blue: 1.0,
                alpha: 1.0
            ),
            secondary: AppRGBA(
                red: 0.7686274509803922,
                green: 0.8117647058823529,
                blue: 0.8470588235294118,
                alpha: 1.0
            ),
            onSecondary: AppRGBA(
                red: 0.1607843137254902,
                green: 0.2,
                blue: 0.23137254901960785,
                alpha: 1.0
            ),
            secondaryContainer: AppRGBA(
                red: 0.24705882352941178,
                green: 0.2901960784313726,
                blue: 0.32941176470588235,
                alpha: 1.0
            ),
            onSecondaryContainer: AppRGBA(
                red: 0.8784313725490196,
                green: 0.9098039215686274,
                blue: 0.9372549019607843,
                alpha: 1.0
            ),
            tertiary: AppRGBA(
                red: 0.8941176470588236,
                green: 0.7215686274509804,
                blue: 0.6549019607843137,
                alpha: 1.0
            ),
            onTertiary: AppRGBA(
                red: 0.2901960784313726,
                green: 0.16862745098039217,
                blue: 0.12549019607843137,
                alpha: 1.0
            ),
            tertiaryContainer: AppRGBA(
                red: 0.4,
                green: 0.2549019607843137,
                blue: 0.20392156862745098,
                alpha: 1.0
            ),
            onTertiaryContainer: AppRGBA(
                red: 1.0,
                green: 0.8588235294117647,
                blue: 0.807843137254902,
                alpha: 1.0
            ),
            error: AppRGBA(
                red: 1.0,
                green: 0.7058823529411765,
                blue: 0.6705882352941176,
                alpha: 1.0
            ),
            onError: AppRGBA(
                red: 0.4117647058823529,
                green: 0.0,
                blue: 0.0196078431372549,
                alpha: 1.0
            ),
            errorContainer: AppRGBA(
                red: 0.5764705882352941,
                green: 0.0,
                blue: 0.0392156862745098,
                alpha: 1.0
            ),
            inverseSurface: AppRGBA(
                red: 0.8823529411764706,
                green: 0.8980392156862745,
                blue: 0.9176470588235294,
                alpha: 1.0
            ),
            inverseOnSurface: AppRGBA(
                red: 0.14901960784313725,
                green: 0.16470588235294117,
                blue: 0.1803921568627451,
                alpha: 1.0
            ),
            inversePrimary: AppRGBA(
                red: 0.3686274509803922,
                green: 0.2901960784313726,
                blue: 0.6039215686274509,
                alpha: 1.0
            ),
            scrim: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            appBackground: AppRGBA(
                red: 0.06274509803921569,
                green: 0.07058823529411765,
                blue: 0.0784313725490196,
                alpha: 1.0
            ),
            surfaceRaised: AppRGBA(
                red: 0.1450980392156863,
                green: 0.16470588235294117,
                blue: 0.1843137254901961,
                alpha: 1.0
            ),
            surfaceCard: AppRGBA(
                red: 0.13333333333333333,
                green: 0.1411764705882353,
                blue: 0.15294117647058825,
                alpha: 1.0
            ),
            surfaceOverlay: AppRGBA(
                red: 0.18823529411764706,
                green: 0.21176470588235294,
                blue: 0.23529411764705882,
                alpha: 1.0
            ),
            surfaceSelected: AppRGBA(
                red: 0.2235294117647059,
                green: 0.21176470588235294,
                blue: 0.27450980392156865,
                alpha: 1.0
            ),
            onSurfaceSelected: AppRGBA(
                red: 0.9137254901960784,
                green: 0.8823529411764706,
                blue: 1.0,
                alpha: 1.0
            ),
            labelAccent: AppRGBA(
                red: 0.9058823529411765,
                green: 0.9176470588235294,
                blue: 0.9333333333333333,
                alpha: 1.0
            ),
            barEdge: AppRGBA(
                red: 0.3058823529411765,
                green: 0.33725490196078434,
                blue: 0.3764705882352941,
                alpha: 0.28
            )
        ),
        groundPattern: .none
    )

    public static let paper = AppTheme(
        id: .paper, name: "Paper", kind: .quiet,
        colors: AppColors(
            background: AppRGBA(
                red: 1.0,
                green: 0.9725490196078431,
                blue: 0.9411764705882353,
                alpha: 1.0
            ),
            onBackground: AppRGBA(
                red: 0.10588235294117647,
                green: 0.10980392156862745,
                blue: 0.12156862745098039,
                alpha: 1.0
            ),
            surface: AppRGBA(
                red: 1.0,
                green: 0.984313725490196,
                blue: 0.9686274509803922,
                alpha: 1.0
            ),
            onSurface: AppRGBA(
                red: 0.10588235294117647,
                green: 0.10980392156862745,
                blue: 0.12156862745098039,
                alpha: 1.0
            ),
            surfaceContainerLowest: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            surfaceContainerLow: AppRGBA(
                red: 1.0,
                green: 0.9529411764705882,
                blue: 0.9058823529411765,
                alpha: 1.0
            ),
            surfaceContainer: AppRGBA(
                red: 0.9686274509803922,
                green: 0.9215686274509803,
                blue: 0.8705882352941177,
                alpha: 1.0
            ),
            surfaceContainerHigh: AppRGBA(
                red: 0.9411764705882353,
                green: 0.8901960784313725,
                blue: 0.8392156862745098,
                alpha: 1.0
            ),
            surfaceContainerHighest: AppRGBA(
                red: 0.9098039215686274,
                green: 0.8627450980392157,
                blue: 0.8117647058823529,
                alpha: 1.0
            ),
            onSurfaceVariant: AppRGBA(
                red: 0.3176470588235294,
                green: 0.28627450980392155,
                blue: 0.2549019607843137,
                alpha: 1.0
            ),
            outline: AppRGBA(
                red: 0.5098039215686274,
                green: 0.4627450980392157,
                blue: 0.4196078431372549,
                alpha: 1.0
            ),
            outlineVariant: AppRGBA(
                red: 0.8235294117647058,
                green: 0.7843137254901961,
                blue: 0.7372549019607844,
                alpha: 1.0
            ),
            primary: AppRGBA(
                red: 0.25098039215686274,
                green: 0.37254901960784315,
                blue: 0.4196078431372549,
                alpha: 1.0
            ),
            onPrimary: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            primaryContainer: AppRGBA(
                red: 0.8274509803921568,
                green: 0.9058823529411765,
                blue: 0.9372549019607843,
                alpha: 1.0
            ),
            onPrimaryContainer: AppRGBA(
                red: 0.03529411764705882,
                green: 0.13725490196078433,
                blue: 0.17647058823529413,
                alpha: 1.0
            ),
            secondary: AppRGBA(
                red: 0.2784313725490196,
                green: 0.41568627450980394,
                blue: 0.3254901960784314,
                alpha: 1.0
            ),
            onSecondary: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            secondaryContainer: AppRGBA(
                red: 0.803921568627451,
                green: 0.9215686274509803,
                blue: 0.8549019607843137,
                alpha: 1.0
            ),
            onSecondaryContainer: AppRGBA(
                red: 0.027450980392156862,
                green: 0.12941176470588237,
                blue: 0.06666666666666667,
                alpha: 1.0
            ),
            tertiary: AppRGBA(
                red: 0.5254901960784314,
                green: 0.3137254901960784,
                blue: 0.3058823529411765,
                alpha: 1.0
            ),
            onTertiary: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            tertiaryContainer: AppRGBA(
                red: 1.0,
                green: 0.8549019607843137,
                blue: 0.8431372549019608,
                alpha: 1.0
            ),
            onTertiaryContainer: AppRGBA(
                red: 0.20392156862745098,
                green: 0.06274509803921569,
                blue: 0.058823529411764705,
                alpha: 1.0
            ),
            error: AppRGBA(
                red: 0.7294117647058823,
                green: 0.10196078431372549,
                blue: 0.10196078431372549,
                alpha: 1.0
            ),
            onError: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            errorContainer: AppRGBA(
                red: 1.0,
                green: 0.8549019607843137,
                blue: 0.8392156862745098,
                alpha: 1.0
            ),
            inverseSurface: AppRGBA(
                red: 0.18823529411764706,
                green: 0.18823529411764706,
                blue: 0.2,
                alpha: 1.0
            ),
            inverseOnSurface: AppRGBA(
                red: 0.9529411764705882,
                green: 0.9372549019607843,
                blue: 0.9176470588235294,
                alpha: 1.0
            ),
            inversePrimary: AppRGBA(
                red: 0.6862745098039216,
                green: 0.796078431372549,
                blue: 0.8313725490196079,
                alpha: 1.0
            ),
            scrim: AppRGBA(
                red: 0.10588235294117647,
                green: 0.10980392156862745,
                blue: 0.12156862745098039,
                alpha: 1.0
            ),
            appBackground: AppRGBA(
                red: 1.0,
                green: 0.9725490196078431,
                blue: 0.9411764705882353,
                alpha: 1.0
            ),
            surfaceRaised: AppRGBA(
                red: 0.9686274509803922,
                green: 0.9215686274509803,
                blue: 0.8705882352941177,
                alpha: 1.0
            ),
            surfaceCard: AppRGBA(
                red: 0.9176470588235294,
                green: 0.8941176470588236,
                blue: 0.8666666666666667,
                alpha: 1.0
            ),
            surfaceOverlay: AppRGBA(
                red: 0.9411764705882353,
                green: 0.8901960784313725,
                blue: 0.8392156862745098,
                alpha: 1.0
            ),
            surfaceSelected: AppRGBA(
                red: 0.8274509803921568,
                green: 0.9058823529411765,
                blue: 0.9372549019607843,
                alpha: 1.0
            ),
            onSurfaceSelected: AppRGBA(
                red: 0.03529411764705882,
                green: 0.13725490196078433,
                blue: 0.17647058823529413,
                alpha: 1.0
            ),
            labelAccent: AppRGBA(
                red: 0.10588235294117647,
                green: 0.10980392156862745,
                blue: 0.12156862745098039,
                alpha: 1.0
            ),
            barEdge: AppRGBA(
                red: 0.8235294117647058,
                green: 0.7843137254901961,
                blue: 0.7372549019607844,
                alpha: 0.28
            )
        ),
        groundPattern: .none
    )

    public static let highContrast = AppTheme(
        id: .highContrast, name: "High Contrast", kind: .quiet,
        colors: AppColors(
            background: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            onBackground: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            surface: AppRGBA(
                red: 0.047058823529411764,
                green: 0.047058823529411764,
                blue: 0.047058823529411764,
                alpha: 1.0
            ),
            onSurface: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            surfaceContainerLowest: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            surfaceContainerLow: AppRGBA(
                red: 0.07058823529411765,
                green: 0.07058823529411765,
                blue: 0.07058823529411765,
                alpha: 1.0
            ),
            surfaceContainer: AppRGBA(
                red: 0.12156862745098039,
                green: 0.12156862745098039,
                blue: 0.12156862745098039,
                alpha: 1.0
            ),
            surfaceContainerHigh: AppRGBA(
                red: 0.17254901960784313,
                green: 0.17254901960784313,
                blue: 0.17254901960784313,
                alpha: 1.0
            ),
            surfaceContainerHighest: AppRGBA(
                red: 0.22745098039215686,
                green: 0.22745098039215686,
                blue: 0.22745098039215686,
                alpha: 1.0
            ),
            onSurfaceVariant: AppRGBA(
                red: 0.9254901960784314,
                green: 0.9254901960784314,
                blue: 0.9254901960784314,
                alpha: 1.0
            ),
            outline: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            outlineVariant: AppRGBA(
                red: 0.4666666666666667,
                green: 0.4666666666666667,
                blue: 0.4666666666666667,
                alpha: 1.0
            ),
            primary: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            onPrimary: AppRGBA(
                red: 0.06666666666666667,
                green: 0.06666666666666667,
                blue: 0.06666666666666667,
                alpha: 1.0
            ),
            primaryContainer: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            onPrimaryContainer: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            secondary: AppRGBA(
                red: 1.0,
                green: 0.8196078431372549,
                blue: 0.4,
                alpha: 1.0
            ),
            onSecondary: AppRGBA(
                red: 0.12549019607843137,
                green: 0.08627450980392157,
                blue: 0.0,
                alpha: 1.0
            ),
            secondaryContainer: AppRGBA(
                red: 0.3607843137254902,
                green: 0.2627450980392157,
                blue: 0.0,
                alpha: 1.0
            ),
            onSecondaryContainer: AppRGBA(
                red: 1.0,
                green: 0.9058823529411765,
                blue: 0.6392156862745098,
                alpha: 1.0
            ),
            tertiary: AppRGBA(
                red: 0.5098039215686274,
                green: 0.8313725490196079,
                blue: 1.0,
                alpha: 1.0
            ),
            onTertiary: AppRGBA(
                red: 0.0,
                green: 0.12156862745098039,
                blue: 0.17647058823529413,
                alpha: 1.0
            ),
            tertiaryContainer: AppRGBA(
                red: 0.0,
                green: 0.30196078431372547,
                blue: 0.40784313725490196,
                alpha: 1.0
            ),
            onTertiaryContainer: AppRGBA(
                red: 0.7607843137254902,
                green: 0.9372549019607843,
                blue: 1.0,
                alpha: 1.0
            ),
            error: AppRGBA(
                red: 1.0,
                green: 0.7058823529411765,
                blue: 0.6705882352941176,
                alpha: 1.0
            ),
            onError: AppRGBA(
                red: 0.4117647058823529,
                green: 0.0,
                blue: 0.0196078431372549,
                alpha: 1.0
            ),
            errorContainer: AppRGBA(
                red: 0.5764705882352941,
                green: 0.0,
                blue: 0.0392156862745098,
                alpha: 1.0
            ),
            inverseSurface: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            inverseOnSurface: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            inversePrimary: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            scrim: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            appBackground: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            surfaceRaised: AppRGBA(
                red: 0.12156862745098039,
                green: 0.12156862745098039,
                blue: 0.12156862745098039,
                alpha: 1.0
            ),
            surfaceCard: AppRGBA(
                red: 0.10196078431372549,
                green: 0.10196078431372549,
                blue: 0.10196078431372549,
                alpha: 1.0
            ),
            surfaceOverlay: AppRGBA(
                red: 0.17254901960784313,
                green: 0.17254901960784313,
                blue: 0.17254901960784313,
                alpha: 1.0
            ),
            surfaceSelected: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            onSurfaceSelected: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            labelAccent: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            barEdge: AppRGBA(
                red: 0.4666666666666667,
                green: 0.4666666666666667,
                blue: 0.4666666666666667,
                alpha: 0.28
            )
        ),
        groundPattern: .none
    )

    public static let oled = AppTheme(
        id: .oled, name: "OLED Reader", kind: .quiet,
        colors: AppColors(
            background: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            onBackground: AppRGBA(
                red: 0.9058823529411765,
                green: 0.9176470588235294,
                blue: 0.9490196078431372,
                alpha: 1.0
            ),
            surface: AppRGBA(
                red: 0.03137254901960784,
                green: 0.03529411764705882,
                blue: 0.043137254901960784,
                alpha: 1.0
            ),
            onSurface: AppRGBA(
                red: 0.9058823529411765,
                green: 0.9176470588235294,
                blue: 0.9490196078431372,
                alpha: 1.0
            ),
            surfaceContainerLowest: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            surfaceContainerLow: AppRGBA(
                red: 0.047058823529411764,
                green: 0.054901960784313725,
                blue: 0.07058823529411765,
                alpha: 1.0
            ),
            surfaceContainer: AppRGBA(
                red: 0.0784313725490196,
                green: 0.09019607843137255,
                blue: 0.11372549019607843,
                alpha: 1.0
            ),
            surfaceContainerHigh: AppRGBA(
                red: 0.12549019607843137,
                green: 0.1411764705882353,
                blue: 0.17254901960784313,
                alpha: 1.0
            ),
            surfaceContainerHighest: AppRGBA(
                red: 0.17647058823529413,
                green: 0.19607843137254902,
                blue: 0.23137254901960785,
                alpha: 1.0
            ),
            onSurfaceVariant: AppRGBA(
                red: 0.7686274509803922,
                green: 0.792156862745098,
                blue: 0.8392156862745098,
                alpha: 1.0
            ),
            outline: AppRGBA(
                red: 0.5529411764705883,
                green: 0.5882352941176471,
                blue: 0.6509803921568628,
                alpha: 1.0
            ),
            outlineVariant: AppRGBA(
                red: 0.24313725490196078,
                green: 0.27450980392156865,
                blue: 0.32941176470588235,
                alpha: 1.0
            ),
            primary: AppRGBA(
                red: 0.7254901960784313,
                green: 0.7803921568627451,
                blue: 1.0,
                alpha: 1.0
            ),
            onPrimary: AppRGBA(
                red: 0.12549019607843137,
                green: 0.16470588235294117,
                blue: 0.3333333333333333,
                alpha: 1.0
            ),
            primaryContainer: AppRGBA(
                red: 0.18823529411764706,
                green: 0.22745098039215686,
                blue: 0.40784313725490196,
                alpha: 1.0
            ),
            onPrimaryContainer: AppRGBA(
                red: 0.8784313725490196,
                green: 0.8980392156862745,
                blue: 1.0,
                alpha: 1.0
            ),
            secondary: AppRGBA(
                red: 0.7490196078431373,
                green: 0.7764705882352941,
                blue: 0.8470588235294118,
                alpha: 1.0
            ),
            onSecondary: AppRGBA(
                red: 0.1607843137254902,
                green: 0.1803921568627451,
                blue: 0.22745098039215686,
                alpha: 1.0
            ),
            secondaryContainer: AppRGBA(
                red: 0.24705882352941178,
                green: 0.27058823529411763,
                blue: 0.3215686274509804,
                alpha: 1.0
            ),
            onSecondaryContainer: AppRGBA(
                red: 0.8666666666666667,
                green: 0.8901960784313725,
                blue: 0.9490196078431372,
                alpha: 1.0
            ),
            tertiary: AppRGBA(
                red: 0.8980392156862745,
                green: 0.7215686274509804,
                blue: 0.7843137254901961,
                alpha: 1.0
            ),
            onTertiary: AppRGBA(
                red: 0.27450980392156865,
                green: 0.1450980392156863,
                blue: 0.20392156862745098,
                alpha: 1.0
            ),
            tertiaryContainer: AppRGBA(
                red: 0.3764705882352941,
                green: 0.23137254901960785,
                blue: 0.2901960784313726,
                alpha: 1.0
            ),
            onTertiaryContainer: AppRGBA(
                red: 1.0,
                green: 0.8509803921568627,
                blue: 0.9019607843137255,
                alpha: 1.0
            ),
            error: AppRGBA(
                red: 1.0,
                green: 0.7058823529411765,
                blue: 0.6705882352941176,
                alpha: 1.0
            ),
            onError: AppRGBA(
                red: 0.4117647058823529,
                green: 0.0,
                blue: 0.0196078431372549,
                alpha: 1.0
            ),
            errorContainer: AppRGBA(
                red: 0.5764705882352941,
                green: 0.0,
                blue: 0.0392156862745098,
                alpha: 1.0
            ),
            inverseSurface: AppRGBA(
                red: 0.8941176470588236,
                green: 0.9058823529411765,
                blue: 0.9372549019607843,
                alpha: 1.0
            ),
            inverseOnSurface: AppRGBA(
                red: 0.10980392156862745,
                green: 0.12156862745098039,
                blue: 0.14901960784313725,
                alpha: 1.0
            ),
            inversePrimary: AppRGBA(
                red: 0.29411764705882354,
                green: 0.36470588235294116,
                blue: 0.6196078431372549,
                alpha: 1.0
            ),
            scrim: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            appBackground: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            surfaceRaised: AppRGBA(
                red: 0.0784313725490196,
                green: 0.09019607843137255,
                blue: 0.11372549019607843,
                alpha: 1.0
            ),
            surfaceCard: AppRGBA(
                red: 0.09803921568627451,
                green: 0.10196078431372549,
                blue: 0.10588235294117647,
                alpha: 1.0
            ),
            surfaceOverlay: AppRGBA(
                red: 0.12549019607843137,
                green: 0.1411764705882353,
                blue: 0.17254901960784313,
                alpha: 1.0
            ),
            surfaceSelected: AppRGBA(
                red: 0.18823529411764706,
                green: 0.22745098039215686,
                blue: 0.40784313725490196,
                alpha: 1.0
            ),
            onSurfaceSelected: AppRGBA(
                red: 0.8784313725490196,
                green: 0.8980392156862745,
                blue: 1.0,
                alpha: 1.0
            ),
            labelAccent: AppRGBA(
                red: 0.9058823529411765,
                green: 0.9176470588235294,
                blue: 0.9490196078431372,
                alpha: 1.0
            ),
            barEdge: AppRGBA(
                red: 0.24313725490196078,
                green: 0.27450980392156865,
                blue: 0.32941176470588235,
                alpha: 0.28
            )
        ),
        groundPattern: .none
    )

    public static let sepia = AppTheme(
        id: .sepia, name: "Sepia Reading", kind: .quiet,
        colors: AppColors(
            background: AppRGBA(
                red: 0.9686274509803922,
                green: 0.9215686274509803,
                blue: 0.8470588235294118,
                alpha: 1.0
            ),
            onBackground: AppRGBA(
                red: 0.12941176470588237,
                green: 0.10196078431372549,
                blue: 0.07058823529411765,
                alpha: 1.0
            ),
            surface: AppRGBA(
                red: 1.0,
                green: 0.9686274509803922,
                blue: 0.9176470588235294,
                alpha: 1.0
            ),
            onSurface: AppRGBA(
                red: 0.12941176470588237,
                green: 0.10196078431372549,
                blue: 0.07058823529411765,
                alpha: 1.0
            ),
            surfaceContainerLowest: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            surfaceContainerLow: AppRGBA(
                red: 0.9921568627450981,
                green: 0.9411764705882353,
                blue: 0.8666666666666667,
                alpha: 1.0
            ),
            surfaceContainer: AppRGBA(
                red: 0.9568627450980393,
                green: 0.8980392156862745,
                blue: 0.807843137254902,
                alpha: 1.0
            ),
            surfaceContainerHigh: AppRGBA(
                red: 0.9176470588235294,
                green: 0.8509803921568627,
                blue: 0.7529411764705882,
                alpha: 1.0
            ),
            surfaceContainerHighest: AppRGBA(
                red: 0.8784313725490196,
                green: 0.807843137254902,
                blue: 0.7019607843137254,
                alpha: 1.0
            ),
            onSurfaceVariant: AppRGBA(
                red: 0.3137254901960784,
                green: 0.2823529411764706,
                blue: 0.23137254901960785,
                alpha: 1.0
            ),
            outline: AppRGBA(
                red: 0.5019607843137255,
                green: 0.4549019607843137,
                blue: 0.39215686274509803,
                alpha: 1.0
            ),
            outlineVariant: AppRGBA(
                red: 0.8156862745098039,
                green: 0.7647058823529411,
                blue: 0.6901960784313725,
                alpha: 1.0
            ),
            primary: AppRGBA(
                red: 0.4,
                green: 0.3137254901960784,
                blue: 0.21568627450980393,
                alpha: 1.0
            ),
            onPrimary: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            primaryContainer: AppRGBA(
                red: 0.9254901960784314,
                green: 0.8470588235294118,
                blue: 0.7372549019607844,
                alpha: 1.0
            ),
            onPrimaryContainer: AppRGBA(
                red: 0.1411764705882353,
                green: 0.10196078431372549,
                blue: 0.050980392156862744,
                alpha: 1.0
            ),
            secondary: AppRGBA(
                red: 0.37254901960784315,
                green: 0.34901960784313724,
                blue: 0.2549019607843137,
                alpha: 1.0
            ),
            onSecondary: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            secondaryContainer: AppRGBA(
                red: 0.9058823529411765,
                green: 0.8666666666666667,
                blue: 0.7490196078431373,
                alpha: 1.0
            ),
            onSecondaryContainer: AppRGBA(
                red: 0.12156862745098039,
                green: 0.10980392156862745,
                blue: 0.050980392156862744,
                alpha: 1.0
            ),
            tertiary: AppRGBA(
                red: 0.4823529411764706,
                green: 0.3058823529411765,
                blue: 0.24705882352941178,
                alpha: 1.0
            ),
            onTertiary: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            tertiaryContainer: AppRGBA(
                red: 1.0,
                green: 0.8588235294117647,
                blue: 0.8117647058823529,
                alpha: 1.0
            ),
            onTertiaryContainer: AppRGBA(
                red: 0.19607843137254902,
                green: 0.07058823529411765,
                blue: 0.027450980392156862,
                alpha: 1.0
            ),
            error: AppRGBA(
                red: 0.7294117647058823,
                green: 0.10196078431372549,
                blue: 0.10196078431372549,
                alpha: 1.0
            ),
            onError: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            errorContainer: AppRGBA(
                red: 1.0,
                green: 0.8549019607843137,
                blue: 0.8392156862745098,
                alpha: 1.0
            ),
            inverseSurface: AppRGBA(
                red: 0.21176470588235294,
                green: 0.1843137254901961,
                blue: 0.1411764705882353,
                alpha: 1.0
            ),
            inverseOnSurface: AppRGBA(
                red: 0.984313725490196,
                green: 0.9333333333333333,
                blue: 0.8549019607843137,
                alpha: 1.0
            ),
            inversePrimary: AppRGBA(
                red: 0.8627450980392157,
                green: 0.7725490196078432,
                blue: 0.6470588235294118,
                alpha: 1.0
            ),
            scrim: AppRGBA(
                red: 0.11372549019607843,
                green: 0.08627450980392157,
                blue: 0.058823529411764705,
                alpha: 1.0
            ),
            appBackground: AppRGBA(
                red: 0.9686274509803922,
                green: 0.9215686274509803,
                blue: 0.8470588235294118,
                alpha: 1.0
            ),
            surfaceRaised: AppRGBA(
                red: 0.9568627450980393,
                green: 0.8980392156862745,
                blue: 0.807843137254902,
                alpha: 1.0
            ),
            surfaceCard: AppRGBA(
                red: 0.8901960784313725,
                green: 0.8431372549019608,
                blue: 0.7725490196078432,
                alpha: 1.0
            ),
            surfaceOverlay: AppRGBA(
                red: 0.9176470588235294,
                green: 0.8509803921568627,
                blue: 0.7529411764705882,
                alpha: 1.0
            ),
            surfaceSelected: AppRGBA(
                red: 0.9254901960784314,
                green: 0.8470588235294118,
                blue: 0.7372549019607844,
                alpha: 1.0
            ),
            onSurfaceSelected: AppRGBA(
                red: 0.1411764705882353,
                green: 0.10196078431372549,
                blue: 0.050980392156862744,
                alpha: 1.0
            ),
            labelAccent: AppRGBA(
                red: 0.12941176470588237,
                green: 0.10196078431372549,
                blue: 0.07058823529411765,
                alpha: 1.0
            ),
            barEdge: AppRGBA(
                red: 0.8156862745098039,
                green: 0.7647058823529411,
                blue: 0.6901960784313725,
                alpha: 0.28
            )
        ),
        groundPattern: .none
    )

    public static let blueprint = AppTheme(
        id: .blueprint, name: "Blueprint", kind: .character,
        colors: AppColors(
            background: AppRGBA(
                red: 0.043137254901960784,
                green: 0.16470588235294117,
                blue: 0.30196078431372547,
                alpha: 1.0
            ),
            onBackground: AppRGBA(
                red: 0.9294117647058824,
                green: 0.9647058823529412,
                blue: 1.0,
                alpha: 1.0
            ),
            surface: AppRGBA(
                red: 0.058823529411764705,
                green: 0.19215686274509805,
                blue: 0.34901960784313724,
                alpha: 1.0
            ),
            onSurface: AppRGBA(
                red: 0.9294117647058824,
                green: 0.9647058823529412,
                blue: 1.0,
                alpha: 1.0
            ),
            surfaceContainerLowest: AppRGBA(
                red: 0.0196078431372549,
                green: 0.10196078431372549,
                blue: 0.2,
                alpha: 1.0
            ),
            surfaceContainerLow: AppRGBA(
                red: 0.058823529411764705,
                green: 0.2,
                blue: 0.3607843137254902,
                alpha: 1.0
            ),
            surfaceContainer: AppRGBA(
                red: 0.07058823529411765,
                green: 0.22745098039215686,
                blue: 0.4,
                alpha: 1.0
            ),
            surfaceContainerHigh: AppRGBA(
                red: 0.10196078431372549,
                green: 0.27058823529411763,
                blue: 0.4549019607843137,
                alpha: 1.0
            ),
            surfaceContainerHighest: AppRGBA(
                red: 0.13725490196078433,
                green: 0.3176470588235294,
                blue: 0.4980392156862745,
                alpha: 1.0
            ),
            onSurfaceVariant: AppRGBA(
                red: 0.6823529411764706,
                green: 0.8156862745098039,
                blue: 0.9333333333333333,
                alpha: 1.0
            ),
            outline: AppRGBA(
                red: 0.5450980392156862,
                green: 0.796078431372549,
                blue: 0.8784313725490196,
                alpha: 1.0
            ),
            outlineVariant: AppRGBA(
                red: 0.24705882352941178,
                green: 0.4470588235294118,
                blue: 0.6274509803921569,
                alpha: 1.0
            ),
            primary: AppRGBA(
                red: 0.6078431372549019,
                green: 0.9058823529411765,
                blue: 1.0,
                alpha: 1.0
            ),
            onPrimary: AppRGBA(
                red: 0.0,
                green: 0.20784313725490197,
                blue: 0.26666666666666666,
                alpha: 1.0
            ),
            primaryContainer: AppRGBA(
                red: 0.054901960784313725,
                green: 0.396078431372549,
                blue: 0.5176470588235295,
                alpha: 1.0
            ),
            onPrimaryContainer: AppRGBA(
                red: 0.8235294117647058,
                green: 0.9647058823529412,
                blue: 1.0,
                alpha: 1.0
            ),
            secondary: AppRGBA(
                red: 1.0,
                green: 0.7843137254901961,
                blue: 0.3411764705882353,
                alpha: 1.0
            ),
            onSecondary: AppRGBA(
                red: 0.24313725490196078,
                green: 0.17647058823529413,
                blue: 0.0,
                alpha: 1.0
            ),
            secondaryContainer: AppRGBA(
                red: 0.3686274509803922,
                green: 0.2627450980392157,
                blue: 0.0,
                alpha: 1.0
            ),
            onSecondaryContainer: AppRGBA(
                red: 1.0,
                green: 0.8901960784313725,
                blue: 0.6313725490196078,
                alpha: 1.0
            ),
            tertiary: AppRGBA(
                red: 0.7215686274509804,
                green: 0.8470588235294118,
                blue: 1.0,
                alpha: 1.0
            ),
            onTertiary: AppRGBA(
                red: 0.09019607843137255,
                green: 0.2,
                blue: 0.3176470588235294,
                alpha: 1.0
            ),
            tertiaryContainer: AppRGBA(
                red: 0.1843137254901961,
                green: 0.2901960784313726,
                blue: 0.4117647058823529,
                alpha: 1.0
            ),
            onTertiaryContainer: AppRGBA(
                red: 0.8431372549019608,
                green: 0.9137254901960784,
                blue: 1.0,
                alpha: 1.0
            ),
            error: AppRGBA(
                red: 1.0,
                green: 0.7058823529411765,
                blue: 0.6705882352941176,
                alpha: 1.0
            ),
            onError: AppRGBA(
                red: 0.4117647058823529,
                green: 0.0,
                blue: 0.0196078431372549,
                alpha: 1.0
            ),
            errorContainer: AppRGBA(
                red: 0.5764705882352941,
                green: 0.0,
                blue: 0.0392156862745098,
                alpha: 1.0
            ),
            inverseSurface: AppRGBA(
                red: 0.8980392156862745,
                green: 0.9529411764705882,
                blue: 1.0,
                alpha: 1.0
            ),
            inverseOnSurface: AppRGBA(
                red: 0.09019607843137255,
                green: 0.18823529411764706,
                blue: 0.2784313725490196,
                alpha: 1.0
            ),
            inversePrimary: AppRGBA(
                red: 0.0,
                green: 0.40784313725490196,
                blue: 0.4980392156862745,
                alpha: 1.0
            ),
            scrim: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            appBackground: AppRGBA(
                red: 0.043137254901960784,
                green: 0.16470588235294117,
                blue: 0.30196078431372547,
                alpha: 1.0
            ),
            surfaceRaised: AppRGBA(
                red: 0.07058823529411765,
                green: 0.22745098039215686,
                blue: 0.4,
                alpha: 1.0
            ),
            surfaceCard: AppRGBA(
                red: 0.10588235294117647,
                green: 0.2196078431372549,
                blue: 0.34901960784313724,
                alpha: 1.0
            ),
            surfaceOverlay: AppRGBA(
                red: 0.10196078431372549,
                green: 0.27058823529411763,
                blue: 0.4549019607843137,
                alpha: 1.0
            ),
            surfaceSelected: AppRGBA(
                red: 0.054901960784313725,
                green: 0.396078431372549,
                blue: 0.5176470588235295,
                alpha: 1.0
            ),
            onSurfaceSelected: AppRGBA(
                red: 0.8235294117647058,
                green: 0.9647058823529412,
                blue: 1.0,
                alpha: 1.0
            ),
            labelAccent: AppRGBA(
                red: 0.6078431372549019,
                green: 0.9058823529411765,
                blue: 1.0,
                alpha: 1.0
            ),
            barEdge: AppRGBA(
                red: 0.6078431372549019,
                green: 0.9058823529411765,
                blue: 1.0,
                alpha: 0.35
            )
        ),
        groundPattern: .grid(spacing: 24.0, lineWidth: 1.0, color: AppRGBA(red: 0.6078431372549019, green: 0.9058823529411765, blue: 1.0, alpha: 0.08))
    )

    public static let panelPop = AppTheme(
        id: .panelPop, name: "Panel Pop", kind: .quiet,
        colors: AppColors(
            background: AppRGBA(
                red: 1.0,
                green: 0.9921568627450981,
                blue: 0.9647058823529412,
                alpha: 1.0
            ),
            onBackground: AppRGBA(
                red: 0.08235294117647059,
                green: 0.09019607843137255,
                blue: 0.10980392156862745,
                alpha: 1.0
            ),
            surface: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            onSurface: AppRGBA(
                red: 0.08235294117647059,
                green: 0.09019607843137255,
                blue: 0.10980392156862745,
                alpha: 1.0
            ),
            surfaceContainerLowest: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            surfaceContainerLow: AppRGBA(
                red: 0.9372549019607843,
                green: 0.9764705882352941,
                blue: 1.0,
                alpha: 1.0
            ),
            surfaceContainer: AppRGBA(
                red: 1.0,
                green: 0.9450980392156862,
                blue: 0.9647058823529412,
                alpha: 1.0
            ),
            surfaceContainerHigh: AppRGBA(
                red: 1.0,
                green: 0.9568627450980393,
                blue: 0.7490196078431373,
                alpha: 1.0
            ),
            surfaceContainerHighest: AppRGBA(
                red: 0.8823529411764706,
                green: 0.9450980392156862,
                blue: 1.0,
                alpha: 1.0
            ),
            onSurfaceVariant: AppRGBA(
                red: 0.20392156862745098,
                green: 0.25882352941176473,
                blue: 0.3215686274509804,
                alpha: 1.0
            ),
            outline: AppRGBA(
                red: 0.23137254901960785,
                green: 0.2784313725490196,
                blue: 0.34509803921568627,
                alpha: 1.0
            ),
            outlineVariant: AppRGBA(
                red: 0.6627450980392157,
                green: 0.7176470588235294,
                blue: 0.788235294117647,
                alpha: 1.0
            ),
            primary: AppRGBA(
                red: 0.0,
                green: 0.43137254901960786,
                blue: 0.5607843137254902,
                alpha: 1.0
            ),
            onPrimary: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            primaryContainer: AppRGBA(
                red: 0.7843137254901961,
                green: 0.9450980392156862,
                blue: 1.0,
                alpha: 1.0
            ),
            onPrimaryContainer: AppRGBA(
                red: 0.0,
                green: 0.12156862745098039,
                blue: 0.1607843137254902,
                alpha: 1.0
            ),
            secondary: AppRGBA(
                red: 0.7843137254901961,
                green: 0.09019607843137255,
                blue: 0.4196078431372549,
                alpha: 1.0
            ),
            onSecondary: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            secondaryContainer: AppRGBA(
                red: 1.0,
                green: 0.8470588235294118,
                blue: 0.9098039215686274,
                alpha: 1.0
            ),
            onSecondaryContainer: AppRGBA(
                red: 0.24705882352941178,
                green: 0.0,
                blue: 0.10980392156862745,
                alpha: 1.0
            ),
            tertiary: AppRGBA(
                red: 0.5411764705882353,
                green: 0.396078431372549,
                blue: 0.0,
                alpha: 1.0
            ),
            onTertiary: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            tertiaryContainer: AppRGBA(
                red: 1.0,
                green: 0.8862745098039215,
                blue: 0.47843137254901963,
                alpha: 1.0
            ),
            onTertiaryContainer: AppRGBA(
                red: 0.16470588235294117,
                green: 0.12549019607843137,
                blue: 0.0,
                alpha: 1.0
            ),
            error: AppRGBA(
                red: 0.7294117647058823,
                green: 0.10196078431372549,
                blue: 0.10196078431372549,
                alpha: 1.0
            ),
            onError: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            errorContainer: AppRGBA(
                red: 1.0,
                green: 0.8549019607843137,
                blue: 0.8392156862745098,
                alpha: 1.0
            ),
            inverseSurface: AppRGBA(
                red: 0.12549019607843137,
                green: 0.13725490196078433,
                blue: 0.16470588235294117,
                alpha: 1.0
            ),
            inverseOnSurface: AppRGBA(
                red: 0.9568627450980393,
                green: 0.9686274509803922,
                blue: 1.0,
                alpha: 1.0
            ),
            inversePrimary: AppRGBA(
                red: 0.47843137254901963,
                green: 0.8509803921568627,
                blue: 1.0,
                alpha: 1.0
            ),
            scrim: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            appBackground: AppRGBA(
                red: 1.0,
                green: 0.9921568627450981,
                blue: 0.9647058823529412,
                alpha: 1.0
            ),
            surfaceRaised: AppRGBA(
                red: 1.0,
                green: 0.9450980392156862,
                blue: 0.9647058823529412,
                alpha: 1.0
            ),
            surfaceCard: AppRGBA(
                red: 0.9176470588235294,
                green: 0.9098039215686274,
                blue: 0.8862745098039215,
                alpha: 1.0
            ),
            surfaceOverlay: AppRGBA(
                red: 1.0,
                green: 0.9568627450980393,
                blue: 0.7490196078431373,
                alpha: 1.0
            ),
            surfaceSelected: AppRGBA(
                red: 0.7843137254901961,
                green: 0.9450980392156862,
                blue: 1.0,
                alpha: 1.0
            ),
            onSurfaceSelected: AppRGBA(
                red: 0.0,
                green: 0.12156862745098039,
                blue: 0.1607843137254902,
                alpha: 1.0
            ),
            labelAccent: AppRGBA(
                red: 0.08235294117647059,
                green: 0.09019607843137255,
                blue: 0.10980392156862745,
                alpha: 1.0
            ),
            barEdge: AppRGBA(
                red: 0.6627450980392157,
                green: 0.7176470588235294,
                blue: 0.788235294117647,
                alpha: 0.28
            )
        ),
        groundPattern: .none
    )

    public static let detective = AppTheme(
        id: .detective, name: "Detective File", kind: .character,
        colors: AppColors(
            background: AppRGBA(
                red: 0.8862745098039215,
                green: 0.7764705882352941,
                blue: 0.5411764705882353,
                alpha: 1.0
            ),
            onBackground: AppRGBA(
                red: 0.16470588235294117,
                green: 0.12156862745098039,
                blue: 0.054901960784313725,
                alpha: 1.0
            ),
            surface: AppRGBA(
                red: 0.9529411764705882,
                green: 0.8862745098039215,
                blue: 0.7372549019607844,
                alpha: 1.0
            ),
            onSurface: AppRGBA(
                red: 0.16470588235294117,
                green: 0.12156862745098039,
                blue: 0.054901960784313725,
                alpha: 1.0
            ),
            surfaceContainerLowest: AppRGBA(
                red: 1.0,
                green: 0.9647058823529412,
                blue: 0.8549019607843137,
                alpha: 1.0
            ),
            surfaceContainerLow: AppRGBA(
                red: 0.9647058823529412,
                green: 0.9019607843137255,
                blue: 0.7529411764705882,
                alpha: 1.0
            ),
            surfaceContainer: AppRGBA(
                red: 0.9411764705882353,
                green: 0.8666666666666667,
                blue: 0.6901960784313725,
                alpha: 1.0
            ),
            surfaceContainerHigh: AppRGBA(
                red: 0.9686274509803922,
                green: 0.9176470588235294,
                blue: 0.796078431372549,
                alpha: 1.0
            ),
            surfaceContainerHighest: AppRGBA(
                red: 0.9215686274509803,
                green: 0.8392156862745098,
                blue: 0.6588235294117647,
                alpha: 1.0
            ),
            onSurfaceVariant: AppRGBA(
                red: 0.35294117647058826,
                green: 0.27450980392156865,
                blue: 0.1568627450980392,
                alpha: 1.0
            ),
            outline: AppRGBA(
                red: 0.47058823529411764,
                green: 0.4196078431372549,
                blue: 0.3215686274509804,
                alpha: 1.0
            ),
            outlineVariant: AppRGBA(
                red: 0.7215686274509804,
                green: 0.6196078431372549,
                blue: 0.41568627450980394,
                alpha: 1.0
            ),
            primary: AppRGBA(
                red: 0.13725490196078433,
                green: 0.23921568627450981,
                blue: 0.35294117647058826,
                alpha: 1.0
            ),
            onPrimary: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            primaryContainer: AppRGBA(
                red: 0.7803921568627451,
                green: 0.8352941176470589,
                blue: 0.9098039215686274,
                alpha: 1.0
            ),
            onPrimaryContainer: AppRGBA(
                red: 0.043137254901960784,
                green: 0.12549019607843137,
                blue: 0.2196078431372549,
                alpha: 1.0
            ),
            secondary: AppRGBA(
                red: 0.5568627450980392,
                green: 0.13333333333333333,
                blue: 0.09803921568627451,
                alpha: 1.0
            ),
            onSecondary: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            secondaryContainer: AppRGBA(
                red: 1.0,
                green: 0.8549019607843137,
                blue: 0.8352941176470589,
                alpha: 1.0
            ),
            onSecondaryContainer: AppRGBA(
                red: 0.2549019607843137,
                green: 0.0,
                blue: 0.00784313725490196,
                alpha: 1.0
            ),
            tertiary: AppRGBA(
                red: 0.5411764705882353,
                green: 0.4196078431372549,
                blue: 0.1843137254901961,
                alpha: 1.0
            ),
            onTertiary: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            tertiaryContainer: AppRGBA(
                red: 1.0,
                green: 0.8705882352941177,
                blue: 0.6274509803921569,
                alpha: 1.0
            ),
            onTertiaryContainer: AppRGBA(
                red: 0.17254901960784313,
                green: 0.12549019607843137,
                blue: 0.0,
                alpha: 1.0
            ),
            error: AppRGBA(
                red: 0.7294117647058823,
                green: 0.10196078431372549,
                blue: 0.10196078431372549,
                alpha: 1.0
            ),
            onError: AppRGBA(
                red: 1.0,
                green: 1.0,
                blue: 1.0,
                alpha: 1.0
            ),
            errorContainer: AppRGBA(
                red: 1.0,
                green: 0.8549019607843137,
                blue: 0.8392156862745098,
                alpha: 1.0
            ),
            inverseSurface: AppRGBA(
                red: 0.2196078431372549,
                green: 0.1843137254901961,
                blue: 0.12549019607843137,
                alpha: 1.0
            ),
            inverseOnSurface: AppRGBA(
                red: 0.9882352941176471,
                green: 0.9254901960784314,
                blue: 0.7803921568627451,
                alpha: 1.0
            ),
            inversePrimary: AppRGBA(
                red: 0.6588235294117647,
                green: 0.7843137254901961,
                blue: 0.9176470588235294,
                alpha: 1.0
            ),
            scrim: AppRGBA(
                red: 0.11372549019607843,
                green: 0.08627450980392157,
                blue: 0.058823529411764705,
                alpha: 1.0
            ),
            appBackground: AppRGBA(
                red: 0.8862745098039215,
                green: 0.7764705882352941,
                blue: 0.5411764705882353,
                alpha: 1.0
            ),
            surfaceRaised: AppRGBA(
                red: 0.9411764705882353,
                green: 0.8666666666666667,
                blue: 0.6901960784313725,
                alpha: 1.0
            ),
            surfaceCard: AppRGBA(
                red: 0.9254901960784314,
                green: 0.8549019607843137,
                blue: 0.7019607843137254,
                alpha: 1.0
            ),
            surfaceOverlay: AppRGBA(
                red: 0.9686274509803922,
                green: 0.9176470588235294,
                blue: 0.796078431372549,
                alpha: 1.0
            ),
            surfaceSelected: AppRGBA(
                red: 0.7803921568627451,
                green: 0.8352941176470589,
                blue: 0.9098039215686274,
                alpha: 1.0
            ),
            onSurfaceSelected: AppRGBA(
                red: 0.043137254901960784,
                green: 0.12549019607843137,
                blue: 0.2196078431372549,
                alpha: 1.0
            ),
            labelAccent: AppRGBA(
                red: 0.5568627450980392,
                green: 0.13333333333333333,
                blue: 0.09803921568627451,
                alpha: 1.0
            ),
            barEdge: AppRGBA(
                red: 0.7215686274509804,
                green: 0.6196078431372549,
                blue: 0.41568627450980394,
                alpha: 1.0
            )
        ),
        groundPattern: .grain(speckSize: 0.5...0.8, tile: 20.0, color: AppRGBA(red: 0.3607843137254902, green: 0.24313725490196078, blue: 0.0784313725490196, alpha: 0.13))
    )

    public static let terminal95 = AppTheme(
        id: .terminal95, name: "Terminal 95", kind: .character,
        colors: AppColors(
            background: AppRGBA(
                red: 0.01568627450980392,
                green: 0.11372549019607843,
                blue: 0.054901960784313725,
                alpha: 1.0
            ),
            onBackground: AppRGBA(
                red: 0.8117647058823529,
                green: 0.9686274509803922,
                blue: 0.8392156862745098,
                alpha: 1.0
            ),
            surface: AppRGBA(
                red: 0.027450980392156862,
                green: 0.12941176470588237,
                blue: 0.058823529411764705,
                alpha: 1.0
            ),
            onSurface: AppRGBA(
                red: 0.8117647058823529,
                green: 0.9686274509803922,
                blue: 0.8392156862745098,
                alpha: 1.0
            ),
            surfaceContainerLowest: AppRGBA(
                red: 0.00392156862745098,
                green: 0.03137254901960784,
                blue: 0.011764705882352941,
                alpha: 1.0
            ),
            surfaceContainerLow: AppRGBA(
                red: 0.0392156862745098,
                green: 0.1450980392156863,
                blue: 0.07450980392156863,
                alpha: 1.0
            ),
            surfaceContainer: AppRGBA(
                red: 0.054901960784313725,
                green: 0.17254901960784313,
                blue: 0.09411764705882353,
                alpha: 1.0
            ),
            surfaceContainerHigh: AppRGBA(
                red: 0.07450980392156863,
                green: 0.21176470588235294,
                blue: 0.12156862745098039,
                alpha: 1.0
            ),
            surfaceContainerHighest: AppRGBA(
                red: 0.10196078431372549,
                green: 0.2549019607843137,
                blue: 0.1568627450980392,
                alpha: 1.0
            ),
            onSurfaceVariant: AppRGBA(
                red: 0.5607843137254902,
                green: 0.8313725490196079,
                blue: 0.611764705882353,
                alpha: 1.0
            ),
            outline: AppRGBA(
                red: 0.3607843137254902,
                green: 0.8941176470588236,
                blue: 0.5254901960784314,
                alpha: 1.0
            ),
            outlineVariant: AppRGBA(
                red: 0.12156862745098039,
                green: 0.35294117647058826,
                blue: 0.19215686274509805,
                alpha: 1.0
            ),
            primary: AppRGBA(
                red: 0.48627450980392156,
                green: 1.0,
                blue: 0.5411764705882353,
                alpha: 1.0
            ),
            onPrimary: AppRGBA(
                red: 0.0,
                green: 0.2235294117647059,
                blue: 0.06274509803921569,
                alpha: 1.0
            ),
            primaryContainer: AppRGBA(
                red: 0.054901960784313725,
                green: 0.35294117647058826,
                blue: 0.14901960784313725,
                alpha: 1.0
            ),
            onPrimaryContainer: AppRGBA(
                red: 0.7843137254901961,
                green: 1.0,
                blue: 0.8156862745098039,
                alpha: 1.0
            ),
            secondary: AppRGBA(
                red: 1.0,
                green: 0.8196078431372549,
                blue: 0.4,
                alpha: 1.0
            ),
            onSecondary: AppRGBA(
                red: 0.22745098039215686,
                green: 0.1568627450980392,
                blue: 0.0,
                alpha: 1.0
            ),
            secondaryContainer: AppRGBA(
                red: 0.35294117647058826,
                green: 0.25098039215686274,
                blue: 0.0,
                alpha: 1.0
            ),
            onSecondaryContainer: AppRGBA(
                red: 1.0,
                green: 0.9098039215686274,
                blue: 0.6509803921568628,
                alpha: 1.0
            ),
            tertiary: AppRGBA(
                red: 0.42745098039215684,
                green: 0.9058823529411765,
                blue: 1.0,
                alpha: 1.0
            ),
            onTertiary: AppRGBA(
                red: 0.0,
                green: 0.21176470588235294,
                blue: 0.25098039215686274,
                alpha: 1.0
            ),
            tertiaryContainer: AppRGBA(
                red: 0.0,
                green: 0.32941176470588235,
                blue: 0.3843137254901961,
                alpha: 1.0
            ),
            onTertiaryContainer: AppRGBA(
                red: 0.7254901960784313,
                green: 0.9568627450980393,
                blue: 1.0,
                alpha: 1.0
            ),
            error: AppRGBA(
                red: 1.0,
                green: 0.7058823529411765,
                blue: 0.6705882352941176,
                alpha: 1.0
            ),
            onError: AppRGBA(
                red: 0.4117647058823529,
                green: 0.0,
                blue: 0.0196078431372549,
                alpha: 1.0
            ),
            errorContainer: AppRGBA(
                red: 0.5764705882352941,
                green: 0.0,
                blue: 0.0392156862745098,
                alpha: 1.0
            ),
            inverseSurface: AppRGBA(
                red: 0.8941176470588236,
                green: 0.9725490196078431,
                blue: 0.9058823529411765,
                alpha: 1.0
            ),
            inverseOnSurface: AppRGBA(
                red: 0.054901960784313725,
                green: 0.17254901960784313,
                blue: 0.09411764705882353,
                alpha: 1.0
            ),
            inversePrimary: AppRGBA(
                red: 0.0,
                green: 0.42745098039215684,
                blue: 0.1607843137254902,
                alpha: 1.0
            ),
            scrim: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            appBackground: AppRGBA(
                red: 0.01568627450980392,
                green: 0.11372549019607843,
                blue: 0.054901960784313725,
                alpha: 1.0
            ),
            surfaceRaised: AppRGBA(
                red: 0.054901960784313725,
                green: 0.17254901960784313,
                blue: 0.09411764705882353,
                alpha: 1.0
            ),
            surfaceCard: AppRGBA(
                red: 0.07450980392156863,
                green: 0.17647058823529413,
                blue: 0.11372549019607843,
                alpha: 1.0
            ),
            surfaceOverlay: AppRGBA(
                red: 0.07450980392156863,
                green: 0.21176470588235294,
                blue: 0.12156862745098039,
                alpha: 1.0
            ),
            surfaceSelected: AppRGBA(
                red: 0.054901960784313725,
                green: 0.35294117647058826,
                blue: 0.14901960784313725,
                alpha: 1.0
            ),
            onSurfaceSelected: AppRGBA(
                red: 0.7843137254901961,
                green: 1.0,
                blue: 0.8156862745098039,
                alpha: 1.0
            ),
            labelAccent: AppRGBA(
                red: 0.48627450980392156,
                green: 1.0,
                blue: 0.5411764705882353,
                alpha: 1.0
            ),
            barEdge: AppRGBA(
                red: 0.48627450980392156,
                green: 1.0,
                blue: 0.5411764705882353,
                alpha: 0.45
            )
        ),
        groundPattern: .dots(spacing: 16.0, radius: 1.0, color: AppRGBA(red: 0.48627450980392156, green: 1.0, blue: 0.5411764705882353, alpha: 0.11))
    )

    public static let crimsonCourt = AppTheme(
        id: .crimsonCourt, name: "Crimson Court", kind: .character,
        colors: AppColors(
            background: AppRGBA(
                red: 0.1568627450980392,
                green: 0.047058823529411764,
                blue: 0.09803921568627451,
                alpha: 1.0
            ),
            onBackground: AppRGBA(
                red: 0.984313725490196,
                green: 0.9019607843137255,
                blue: 0.9254901960784314,
                alpha: 1.0
            ),
            surface: AppRGBA(
                red: 0.1803921568627451,
                green: 0.06274509803921569,
                blue: 0.11372549019607843,
                alpha: 1.0
            ),
            onSurface: AppRGBA(
                red: 0.984313725490196,
                green: 0.9019607843137255,
                blue: 0.9254901960784314,
                alpha: 1.0
            ),
            surfaceContainerLowest: AppRGBA(
                red: 0.06274509803921569,
                green: 0.01568627450980392,
                blue: 0.0392156862745098,
                alpha: 1.0
            ),
            surfaceContainerLow: AppRGBA(
                red: 0.18823529411764706,
                green: 0.07058823529411765,
                blue: 0.12156862745098039,
                alpha: 1.0
            ),
            surfaceContainer: AppRGBA(
                red: 0.2196078431372549,
                green: 0.08627450980392157,
                blue: 0.14901960784313725,
                alpha: 1.0
            ),
            surfaceContainerHigh: AppRGBA(
                red: 0.27058823529411763,
                green: 0.10588235294117647,
                blue: 0.1843137254901961,
                alpha: 1.0
            ),
            surfaceContainerHighest: AppRGBA(
                red: 0.3176470588235294,
                green: 0.13333333333333333,
                blue: 0.2196078431372549,
                alpha: 1.0
            ),
            onSurfaceVariant: AppRGBA(
                red: 0.9058823529411765,
                green: 0.7058823529411765,
                blue: 0.7647058823529411,
                alpha: 1.0
            ),
            outline: AppRGBA(
                red: 0.7686274509803922,
                green: 0.47843137254901963,
                blue: 0.5529411764705883,
                alpha: 1.0
            ),
            outlineVariant: AppRGBA(
                red: 0.43137254901960786,
                green: 0.18823529411764706,
                blue: 0.2823529411764706,
                alpha: 1.0
            ),
            primary: AppRGBA(
                red: 1.0,
                green: 0.4196078431372549,
                blue: 0.5254901960784314,
                alpha: 1.0
            ),
            onPrimary: AppRGBA(
                red: 0.29411764705882354,
                green: 0.0,
                blue: 0.08235294117647059,
                alpha: 1.0
            ),
            primaryContainer: AppRGBA(
                red: 0.4980392156862745,
                green: 0.10980392156862745,
                blue: 0.20784313725490197,
                alpha: 1.0
            ),
            onPrimaryContainer: AppRGBA(
                red: 1.0,
                green: 0.8509803921568627,
                blue: 0.8784313725490196,
                alpha: 1.0
            ),
            secondary: AppRGBA(
                red: 0.9098039215686274,
                green: 0.7607843137254902,
                blue: 0.4627450980392157,
                alpha: 1.0
            ),
            onSecondary: AppRGBA(
                red: 0.22745098039215686,
                green: 0.1607843137254902,
                blue: 0.0,
                alpha: 1.0
            ),
            secondaryContainer: AppRGBA(
                red: 0.34901960784313724,
                green: 0.25098039215686274,
                blue: 0.0,
                alpha: 1.0
            ),
            onSecondaryContainer: AppRGBA(
                red: 1.0,
                green: 0.8941176470588236,
                blue: 0.6549019607843137,
                alpha: 1.0
            ),
            tertiary: AppRGBA(
                red: 0.7843137254901961,
                green: 0.7137254901960784,
                blue: 1.0,
                alpha: 1.0
            ),
            onTertiary: AppRGBA(
                red: 0.18823529411764706,
                green: 0.09411764705882353,
                blue: 0.37254901960784315,
                alpha: 1.0
            ),
            tertiaryContainer: AppRGBA(
                red: 0.2901960784313726,
                green: 0.19607843137254902,
                blue: 0.4745098039215686,
                alpha: 1.0
            ),
            onTertiaryContainer: AppRGBA(
                red: 0.9058823529411765,
                green: 0.8666666666666667,
                blue: 1.0,
                alpha: 1.0
            ),
            error: AppRGBA(
                red: 1.0,
                green: 0.7058823529411765,
                blue: 0.6705882352941176,
                alpha: 1.0
            ),
            onError: AppRGBA(
                red: 0.4117647058823529,
                green: 0.0,
                blue: 0.0196078431372549,
                alpha: 1.0
            ),
            errorContainer: AppRGBA(
                red: 0.5764705882352941,
                green: 0.0,
                blue: 0.0392156862745098,
                alpha: 1.0
            ),
            inverseSurface: AppRGBA(
                red: 0.9725490196078431,
                green: 0.9098039215686274,
                blue: 0.9333333333333333,
                alpha: 1.0
            ),
            inverseOnSurface: AppRGBA(
                red: 0.2196078431372549,
                green: 0.08627450980392157,
                blue: 0.14901960784313725,
                alpha: 1.0
            ),
            inversePrimary: AppRGBA(
                red: 0.6313725490196078,
                green: 0.18823529411764706,
                blue: 0.2901960784313726,
                alpha: 1.0
            ),
            scrim: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            appBackground: AppRGBA(
                red: 0.1568627450980392,
                green: 0.047058823529411764,
                blue: 0.09803921568627451,
                alpha: 1.0
            ),
            surfaceRaised: AppRGBA(
                red: 0.2196078431372549,
                green: 0.08627450980392157,
                blue: 0.14901960784313725,
                alpha: 1.0
            ),
            surfaceCard: AppRGBA(
                red: 0.22745098039215686,
                green: 0.11372549019607843,
                blue: 0.1607843137254902,
                alpha: 1.0
            ),
            surfaceOverlay: AppRGBA(
                red: 0.27058823529411763,
                green: 0.10588235294117647,
                blue: 0.1843137254901961,
                alpha: 1.0
            ),
            surfaceSelected: AppRGBA(
                red: 0.4980392156862745,
                green: 0.10980392156862745,
                blue: 0.20784313725490197,
                alpha: 1.0
            ),
            onSurfaceSelected: AppRGBA(
                red: 1.0,
                green: 0.8509803921568627,
                blue: 0.8784313725490196,
                alpha: 1.0
            ),
            labelAccent: AppRGBA(
                red: 0.9098039215686274,
                green: 0.7607843137254902,
                blue: 0.4627450980392157,
                alpha: 1.0
            ),
            barEdge: AppRGBA(
                red: 0.9098039215686274,
                green: 0.7607843137254902,
                blue: 0.4627450980392157,
                alpha: 0.45
            )
        ),
        groundPattern: .none
    )

    public static let vhsNight = AppTheme(
        id: .vhsNight, name: "VHS Night", kind: .character,
        colors: AppColors(
            background: AppRGBA(
                red: 0.08627450980392157,
                green: 0.06274509803921569,
                blue: 0.1843137254901961,
                alpha: 1.0
            ),
            onBackground: AppRGBA(
                red: 0.9411764705882353,
                green: 0.9254901960784314,
                blue: 1.0,
                alpha: 1.0
            ),
            surface: AppRGBA(
                red: 0.10980392156862745,
                green: 0.08235294117647059,
                blue: 0.2196078431372549,
                alpha: 1.0
            ),
            onSurface: AppRGBA(
                red: 0.9411764705882353,
                green: 0.9254901960784314,
                blue: 1.0,
                alpha: 1.0
            ),
            surfaceContainerLowest: AppRGBA(
                red: 0.0392156862745098,
                green: 0.027450980392156862,
                blue: 0.09411764705882353,
                alpha: 1.0
            ),
            surfaceContainerLow: AppRGBA(
                red: 0.11764705882352941,
                green: 0.09019607843137255,
                blue: 0.23529411764705882,
                alpha: 1.0
            ),
            surfaceContainer: AppRGBA(
                red: 0.1411764705882353,
                green: 0.10980392156862745,
                blue: 0.27450980392156865,
                alpha: 1.0
            ),
            surfaceContainerHigh: AppRGBA(
                red: 0.17647058823529413,
                green: 0.1411764705882353,
                blue: 0.33725490196078434,
                alpha: 1.0
            ),
            surfaceContainerHighest: AppRGBA(
                red: 0.21568627450980393,
                green: 0.17647058823529413,
                blue: 0.39215686274509803,
                alpha: 1.0
            ),
            onSurfaceVariant: AppRGBA(
                red: 0.7607843137254902,
                green: 0.7215686274509804,
                blue: 0.9019607843137255,
                alpha: 1.0
            ),
            outline: AppRGBA(
                red: 0.6078431372549019,
                green: 0.5803921568627451,
                blue: 0.7607843137254902,
                alpha: 1.0
            ),
            outlineVariant: AppRGBA(
                red: 0.2901960784313726,
                green: 0.24705882352941178,
                blue: 0.47058823529411764,
                alpha: 1.0
            ),
            primary: AppRGBA(
                red: 0.4980392156862745,
                green: 0.9019607843137255,
                blue: 0.9490196078431372,
                alpha: 1.0
            ),
            onPrimary: AppRGBA(
                red: 0.0196078431372549,
                green: 0.1843137254901961,
                blue: 0.20784313725490197,
                alpha: 1.0
            ),
            primaryContainer: AppRGBA(
                red: 0.11764705882352941,
                green: 0.3254901960784314,
                blue: 0.3764705882352941,
                alpha: 1.0
            ),
            onPrimaryContainer: AppRGBA(
                red: 0.7725490196078432,
                green: 0.9686274509803922,
                blue: 0.9882352941176471,
                alpha: 1.0
            ),
            secondary: AppRGBA(
                red: 1.0,
                green: 0.3607843137254902,
                blue: 0.6588235294117647,
                alpha: 1.0
            ),
            onSecondary: AppRGBA(
                red: 0.35294117647058826,
                green: 0.0,
                blue: 0.18823529411764706,
                alpha: 1.0
            ),
            secondaryContainer: AppRGBA(
                red: 0.5215686274509804,
                green: 0.12549019607843137,
                blue: 0.35294117647058826,
                alpha: 1.0
            ),
            onSecondaryContainer: AppRGBA(
                red: 1.0,
                green: 0.8509803921568627,
                blue: 0.9176470588235294,
                alpha: 1.0
            ),
            tertiary: AppRGBA(
                red: 0.8823529411764706,
                green: 0.8431372549019608,
                blue: 0.7294117647058823,
                alpha: 1.0
            ),
            onTertiary: AppRGBA(
                red: 0.21176470588235294,
                green: 0.18823529411764706,
                blue: 0.09019607843137255,
                alpha: 1.0
            ),
            tertiaryContainer: AppRGBA(
                red: 0.30980392156862746,
                green: 0.2784313725490196,
                blue: 0.17254901960784313,
                alpha: 1.0
            ),
            onTertiaryContainer: AppRGBA(
                red: 0.996078431372549,
                green: 0.9372549019607843,
                blue: 0.796078431372549,
                alpha: 1.0
            ),
            error: AppRGBA(
                red: 1.0,
                green: 0.7058823529411765,
                blue: 0.6705882352941176,
                alpha: 1.0
            ),
            onError: AppRGBA(
                red: 0.4117647058823529,
                green: 0.0,
                blue: 0.0196078431372549,
                alpha: 1.0
            ),
            errorContainer: AppRGBA(
                red: 0.5764705882352941,
                green: 0.0,
                blue: 0.0392156862745098,
                alpha: 1.0
            ),
            inverseSurface: AppRGBA(
                red: 0.9254901960784314,
                green: 0.9176470588235294,
                blue: 0.9568627450980393,
                alpha: 1.0
            ),
            inverseOnSurface: AppRGBA(
                red: 0.17647058823529413,
                green: 0.1411764705882353,
                blue: 0.33725490196078434,
                alpha: 1.0
            ),
            inversePrimary: AppRGBA(
                red: 0.0,
                green: 0.40784313725490196,
                blue: 0.4549019607843137,
                alpha: 1.0
            ),
            scrim: AppRGBA(
                red: 0.0,
                green: 0.0,
                blue: 0.0,
                alpha: 1.0
            ),
            appBackground: AppRGBA(
                red: 0.08627450980392157,
                green: 0.06274509803921569,
                blue: 0.1843137254901961,
                alpha: 1.0
            ),
            surfaceRaised: AppRGBA(
                red: 0.1411764705882353,
                green: 0.10980392156862745,
                blue: 0.27450980392156865,
                alpha: 1.0
            ),
            surfaceCard: AppRGBA(
                red: 0.14901960784313725,
                green: 0.13333333333333333,
                blue: 0.2549019607843137,
                alpha: 1.0
            ),
            surfaceOverlay: AppRGBA(
                red: 0.17647058823529413,
                green: 0.1411764705882353,
                blue: 0.33725490196078434,
                alpha: 1.0
            ),
            surfaceSelected: AppRGBA(
                red: 0.11764705882352941,
                green: 0.3254901960784314,
                blue: 0.3764705882352941,
                alpha: 1.0
            ),
            onSurfaceSelected: AppRGBA(
                red: 0.7725490196078432,
                green: 0.9686274509803922,
                blue: 0.9882352941176471,
                alpha: 1.0
            ),
            labelAccent: AppRGBA(
                red: 1.0,
                green: 0.3607843137254902,
                blue: 0.6588235294117647,
                alpha: 1.0
            ),
            barEdge: AppRGBA(
                red: 1.0,
                green: 0.3607843137254902,
                blue: 0.6588235294117647,
                alpha: 0.6
            )
        ),
        groundPattern: .scanlines(spacing: 2.0, lineWidth: 1.0, color: AppRGBA(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.04))
    )

    public static let themes: [AppTheme] = [
        graphite,
        paper,
        highContrast,
        oled,
        sepia,
        blueprint,
        panelPop,
        detective,
        terminal95,
        crimsonCourt,
        vhsNight,
    ]

    /// dp in the app, px here (1 dp = 1 px in the previews). Window classes: Compact under 600 dp,
    /// Medium 600 to 839, Expanded from 840 (AppWindowSize).
    public enum Spacing {
        /// Screen margin from 600 dp (Medium and Expanded): the distance from the window or the
        /// rail's hairline to content, on every screen. The top bar's glass edge sits on it too.
        public static let gutter: CGFloat = 24.0
        /// Screen margin under 600 dp (phones).
        public static let gutterCompact: CGFloat = 16.0
        /// Status bar to the top bar's glass.
        public static let barTop: CGFloat = 12.0
        /// The top bar (AppTopBar).
        public static let barHeight: CGFloat = 56.0
        /// Below the bar; with bar-top and bar-height makes the 76 content inset.
        public static let barBottom: CGFloat = 8.0
        /// First content below the 76 inset, on every screen (84 from the status bar). Both panes
        /// of a two-pane screen start here.
        public static let contentTop: CGFloat = 8.0
        /// Space after the last content of a scrolling screen, above the navigation bar inset.
        public static let contentBottom: CGFloat = 24.0
        /// Between sections on a page: reading card to shelves, one settings group to the next,
        /// journal panels.
        public static let sectionGap: CGFloat = 24.0
        /// A heading or group label to the thing it heads.
        public static let headingGap: CGFloat = 8.0
        /// Between cover tiles, across and down, and between side-by-side panels.
        public static let gridGap: CGFloat = 16.0
        /// Inside every panel, card, sheet and row: AppSettingsRow, AppPanelHeader, AppFormRow, the
        /// reading card, journal panels, side-sheet bodies.
        public static let inset: CGFloat = 20.0
        /// Inside a dialog card (AppDialogCard, AppListDialog) and an empty state.
        public static let insetDialog: CGFloat = 24.0
        /// Inside a dropdown menu: items, headings and any control in it.
        public static let insetMenu: CGFloat = 16.0
        /// Minimum height of a settings row; 52 for a value row inside a sheet.
        public static let rowHeight: CGFloat = 64.0
        /// Icon size in rows, bars and buttons.
        public static let icon: CGFloat = 24.0
        /// Leading icon to text in a row; dividers start at inset + icon + icon-gap (60).
        public static let iconGap: CGFloat = 16.0
        /// Every side sheet (book page, filters, downloads, journal day). Under 600 dp it becomes a
        /// bottom sheet.
        public static let sheetWidth: CGFloat = 400.0
        /// Window edge to a side sheet or floating panel.
        public static let sheetMargin: CGFloat = 12.0
        /// The list pane of a two-pane screen (the settings hub beside its open page).
        public static let listPaneWidth: CGFloat = 320.0
        /// Maximum width of a dialog card.
        public static let dialogWidth: CGFloat = 380.0

        public static let all: [AppNamedToken<CGFloat>] = [
            AppNamedToken(name: "gutter", value: gutter),
            AppNamedToken(name: "gutter-compact", value: gutterCompact),
            AppNamedToken(name: "bar-top", value: barTop),
            AppNamedToken(name: "bar-height", value: barHeight),
            AppNamedToken(name: "bar-bottom", value: barBottom),
            AppNamedToken(name: "content-top", value: contentTop),
            AppNamedToken(name: "content-bottom", value: contentBottom),
            AppNamedToken(name: "section-gap", value: sectionGap),
            AppNamedToken(name: "heading-gap", value: headingGap),
            AppNamedToken(name: "grid-gap", value: gridGap),
            AppNamedToken(name: "inset", value: inset),
            AppNamedToken(name: "inset-dialog", value: insetDialog),
            AppNamedToken(name: "inset-menu", value: insetMenu),
            AppNamedToken(name: "row-height", value: rowHeight),
            AppNamedToken(name: "icon", value: icon),
            AppNamedToken(name: "icon-gap", value: iconGap),
            AppNamedToken(name: "sheet-width", value: sheetWidth),
            AppNamedToken(name: "sheet-margin", value: sheetMargin),
            AppNamedToken(name: "list-pane-width", value: listPaneWidth),
            AppNamedToken(name: "dialog-width", value: dialogWidth),
        ]
    }

    public enum Radius {
        /// Book covers and cover thumbnails.
        public static let radiusCover: CGFloat = 6.0
        /// Text fields, the search field, the segmented row's track, menus, list rows that
        /// highlight, theme tiles' inner preview. Fields and tracks hold things; they are not
        /// pills.
        public static let radiusControl: CGFloat = 12.0
        /// A part inside a radius-control container with 4 around it: the segments of a segmented
        /// row (12 less the padding).
        public static let radiusInner: CGFloat = 8.0
        /// Panels, settings groups, the reading card, the top bar, journal panels.
        public static let radiusContainer: CGFloat = 20.0
        /// Dialogs, bottom sheets, side sheets and reader bars.
        public static let radiusSheet: CGFloat = 28.0
        /// Things you tap to act or pick: buttons, chips, tab pills. Not fields, tracks or status.
        public static let radiusPill: CGFloat = 999.0

        public static let all: [AppNamedToken<CGFloat>] = [
            AppNamedToken(name: "radius-cover", value: radiusCover),
            AppNamedToken(name: "radius-control", value: radiusControl),
            AppNamedToken(name: "radius-inner", value: radiusInner),
            AppNamedToken(name: "radius-container", value: radiusContainer),
            AppNamedToken(name: "radius-sheet", value: radiusSheet),
            AppNamedToken(name: "radius-pill", value: radiusPill),
        ]
    }

    public static let fontFaces: [AppFontFace] = [
        AppFontFace(family: "Manrope", file: "fonts/manrope.ttf",
                    weight: 200...800, style: "normal"),
    ]

    public enum Typography {
        /// AppScreenTitle: a title that IS the content (a series, a Kavita list, a first-launch
        /// question). 26/30 on phones. Never a screen's own name.
        public static let displayTitle = AppTextStyle(
            size: 36.0, lineHeight: 41.0, weight: 800,
            letterSpacingEm: -0.05, family: .sans, group: "Titles"
        )
        /// The journal's period between its arrows. 26 on phones.
        public static let periodTitle = AppTextStyle(
            size: 30.0, lineHeight: 36.0, weight: 790,
            letterSpacingEm: -0.04, family: .sans, group: "Titles"
        )
        /// A heading on the page ground above a grid, list or run of rows, flush with the gutter
        /// (About, Similar titles, Reading order). The same size on phones. A count beside it uses
        /// count.
        public static let sectionHeading = AppTextStyle(
            size: 20.0, lineHeight: 24.0, weight: 790,
            letterSpacingEm: -0.041, family: .sans, group: "Titles"
        )
        /// AppPanelHeader: the title of a side sheet, bottom sheet or reader panel. Every sheet
        /// uses it; no sheet draws its own.
        public static let panelTitle = AppTextStyle(
            size: 21.0, lineHeight: 26.0, weight: 780,
            letterSpacingEm: -0.038, family: .sans, group: "Titles"
        )
        /// The label above a group of rows or tiles on a page (AppSettingsGroup), in on-surface-
        /// variant, flush with the rows' edge.
        public static let groupLabel = AppTextStyle(
            size: 14.0, lineHeight: 18.0, weight: 650,
            letterSpacingEm: -0.014, family: .sans, group: "Titles"
        )
        /// A section label inside a sheet or dialog (filters, book page, What's new), in on-
        /// surface.
        public static let sheetLabel = AppTextStyle(
            size: 17.0, lineHeight: 21.0, weight: 790,
            letterSpacingEm: -0.045, family: .sans, group: "Titles"
        )
        /// AppMenuHeading inside a dropdown menu, in on-surface-variant.
        public static let menuHeading = AppTextStyle(
            size: 12.0, lineHeight: 16.0, weight: 650,
            letterSpacingEm: -0.015, family: .sans, group: "Titles"
        )
        /// A label over a cover-tinted title: the reading card's "Continue reading", the Finished
        /// screen's "Finished", a dialog's "List finished". Sentence case, no tracking, in the
        /// cover's accent. No capitals and no wide tracking: a label is told apart by colour and
        /// weight.
        public static let overline = AppTextStyle(
            size: 12.0, lineHeight: 16.0, weight: 800,
            letterSpacingEm: 0.015, family: .sans, group: "Titles"
        )
        /// Material titleMedium: the title of a row (AppSettingsRow), a book row's title at 15.
        public static let rowTitle = AppTextStyle(
            size: 16.0, lineHeight: 22.0, weight: 690,
            letterSpacingEm: -0.0225, family: .sans, group: "Text"
        )
        /// Material bodyLarge: paragraphs and field text.
        public static let bodyLarge = AppTextStyle(
            size: 16.0, lineHeight: 22.0, weight: 520,
            letterSpacingEm: -0.018, family: .sans, group: "Text"
        )
        /// Material bodyMedium: supporting lines under a row title, in on-surface-variant.
        public static let bodyMedium = AppTextStyle(
            size: 14.0, lineHeight: 20.0, weight: 510,
            letterSpacingEm: -0.012, family: .sans, group: "Text"
        )
        /// Material bodySmall: footnotes and captions.
        public static let bodySmall = AppTextStyle(
            size: 12.0, lineHeight: 16.0, weight: 510,
            letterSpacingEm: -0.015, family: .sans, group: "Text"
        )
        /// Material labelLarge: buttons and chips.
        public static let button = AppTextStyle(
            size: 14.0, lineHeight: 20.0, weight: 690,
            letterSpacingEm: -0.02, family: .sans, group: "Text"
        )
        /// A count after a chip or tab label, at 70% of the label colour; beside a section heading
        /// 15 at weight 650 in on-surface-variant. Tabular figures, like every count, percentage,
        /// time and stat.
        public static let count = AppTextStyle(
            size: 12.0, lineHeight: 16.0, weight: 510,
            letterSpacingEm: -0.015, family: .sans, group: "Text"
        )
        /// Material labelMedium: a panel header's subtitle, tile meta.
        public static let labelMedium = AppTextStyle(
            size: 12.0, lineHeight: 16.0, weight: 650,
            letterSpacingEm: -0.015, family: .sans, group: "Text"
        )
        /// Material labelSmall: the smallest text, on tiles.
        public static let labelSmall = AppTextStyle(
            size: 11.0, lineHeight: 16.0, weight: 650,
            letterSpacingEm: -0.015, family: .sans, group: "Text"
        )

        public static let all: [AppNamedToken<AppTextStyle>] = [
            AppNamedToken(name: "display-title", value: displayTitle),
            AppNamedToken(name: "period-title", value: periodTitle),
            AppNamedToken(name: "section-heading", value: sectionHeading),
            AppNamedToken(name: "panel-title", value: panelTitle),
            AppNamedToken(name: "group-label", value: groupLabel),
            AppNamedToken(name: "sheet-label", value: sheetLabel),
            AppNamedToken(name: "menu-heading", value: menuHeading),
            AppNamedToken(name: "overline", value: overline),
            AppNamedToken(name: "row-title", value: rowTitle),
            AppNamedToken(name: "body-large", value: bodyLarge),
            AppNamedToken(name: "body-medium", value: bodyMedium),
            AppNamedToken(name: "body-small", value: bodySmall),
            AppNamedToken(name: "button", value: button),
            AppNamedToken(name: "count", value: count),
            AppNamedToken(name: "label-medium", value: labelMedium),
            AppNamedToken(name: "label-small", value: labelSmall),
        ]
    }
}
