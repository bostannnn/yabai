import CoreModel

public struct ThemePreviewSwatches: Hashable, Sendable {
  public var surface: UInt32
  public var reader: UInt32
  public var sync: UInt32
  public var source: UInt32
  public init(
    surface: UInt32,
    reader: UInt32,
    sync: UInt32,
    source: UInt32
  ) {
    self.surface = surface
    self.reader = reader
    self.sync = sync
    self.source = source
  }
}

public enum ThemeMode: String, CaseIterable, Hashable, Sendable {
  case system = "system"
  case paper = "paper"
  case graphite = "graphite"
  case highContrast = "high_contrast"
  case oledReader = "oled_reader"
  case sepiaReading = "sepia_reading"
  case terminal95 = "terminal_95"
  case crimsonCourt = "crimson_court"
  case panelPop = "panel_pop"
  case blueprint = "blueprint"
  case vhsNight = "vhs_night"
  case detectiveFile = "detective_file"
  case light = "light"
  case dark = "dark"
  public var storageValue: String { rawValue }
  public var label: String {
    switch self {
    case .system: "System"
    case .paper: "Paper"
    case .graphite: "Graphite"
    case .highContrast: "High Contrast"
    case .oledReader: "OLED Reader"
    case .sepiaReading: "Sepia Reading"
    case .terminal95: "Terminal 95"
    case .crimsonCourt: "Crimson Court"
    case .panelPop: "Panel Pop"
    case .blueprint: "Blueprint"
    case .vhsNight: "VHS Night"
    case .detectiveFile: "Detective File"
    case .light: "Light"
    case .dark: "Dark"
    }
  }
  public var description: String {
    switch self {
    case .system: "Follow the phone's appearance: Paper in light, Graphite in dark."
    case .paper:
      "Use warm paper surfaces with clearer separation between cards, sheets, and navigation."
    case .graphite: "Use neutral dark surfaces with stronger layer contrast for repeated browsing."
    case .highContrast: "Use bright text, firm outlines, and stronger selected states."
    case .oledReader:
      "Use near-black app chrome with restrained raised surfaces for low-light reading."
    case .sepiaReading:
      "Use amber paper surfaces and muted chrome for a softer reading-adjacent app shell."
    case .terminal95:
      "Use phosphor green, amber, and cyan accents over deep terminal-black browsing surfaces."
    case .crimsonCourt: "Use blood-red chrome, antique gold accents, and candlelit gothic surfaces."
    case .panelPop:
      "Use loud comic-shop color with ink-heavy text, cyan panels, pink accents, and lemon highlights."
    case .blueprint:
      "Use drafting-blue surfaces, precise cyan linework, and technical diagram accents."
    case .vhsNight: "Use washed analog blacks, faded cyan, tracking red, and tape-label surfaces."
    case .detectiveFile:
      "Use manila folder surfaces, typewriter ink, evidence red, and case-file blue."
    case .light: "Legacy light theme. New selections use Paper."
    case .dark: "Legacy dark theme. New selections use Graphite."
    }
  }
  public var previewSwatches: ThemePreviewSwatches {
    switch self {
    case .system:
      ThemePreviewSwatches(
        surface: 0xFFE8_EEF7, reader: 0xFF46_67A5, sync: 0xFF5E_6F49, source: 0xFF7A_5570)
    case .paper:
      ThemePreviewSwatches(
        surface: 0xFFFF_F8F0, reader: 0xFF40_5F6B, sync: 0xFF47_6A53, source: 0xFF86_504E)
    case .graphite:
      ThemePreviewSwatches(
        surface: 0xFF19_1C20, reader: 0xFF9F_CBDB, sync: 0xFFB2_D3BC, source: 0xFFFF_B4AB)
    case .highContrast:
      ThemePreviewSwatches(
        surface: 0xFF00_0000, reader: 0xFFFF_FFFF, sync: 0xFFFF_FF00, source: 0xFF00_E5FF)
    case .oledReader:
      ThemePreviewSwatches(
        surface: 0xFF00_0000, reader: 0xFF8F_A7FF, sync: 0xFF75_D09A, source: 0xFFE9_B4FF)
    case .sepiaReading:
      ThemePreviewSwatches(
        surface: 0xFFFF_F3DE, reader: 0xFF7B_5B31, sync: 0xFF60_764A, source: 0xFF8A_574A)
    case .terminal95:
      ThemePreviewSwatches(
        surface: 0xFF04_1D0E, reader: 0xFF7C_FF8A, sync: 0xFFFF_D166, source: 0xFF6D_E7FF)
    case .crimsonCourt:
      ThemePreviewSwatches(
        surface: 0xFF28_0C19, reader: 0xFFFF_6B86, sync: 0xFFE8_C276, source: 0xFFC8_B6FF)
    case .panelPop:
      ThemePreviewSwatches(
        surface: 0xFFFF_FDF6, reader: 0xFF00_6E8F, sync: 0xFFC8_176B, source: 0xFF8A_6500)
    case .blueprint:
      ThemePreviewSwatches(
        surface: 0xFF0B_2A4D, reader: 0xFF9B_E7FF, sync: 0xFFFF_C857, source: 0xFFB8_D8FF)
    case .vhsNight:
      ThemePreviewSwatches(
        surface: 0xFF16_102F, reader: 0xFF7F_E6F2, sync: 0xFFFF_5CA8, source: 0xFFE1_D7BA)
    case .detectiveFile:
      ThemePreviewSwatches(
        surface: 0xFFE2_C68A, reader: 0xFF23_3D5A, sync: 0xFF8E_2219, source: 0xFF8A_6B2F)
    case .light:
      ThemePreviewSwatches(
        surface: 0xFFFF_F8F0, reader: 0xFF40_5F6B, sync: 0xFF47_6A53, source: 0xFF86_504E)
    case .dark:
      ThemePreviewSwatches(
        surface: 0xFF19_1C20, reader: 0xFF9F_CBDB, sync: 0xFFB2_D3BC, source: 0xFFFF_B4AB)
    }
  }
  public var usesDynamicColor: Bool { false }
  public var followsDevice: Bool { self == .system }
  public var isDark: Bool {
    switch self {
    case .graphite, .highContrast, .oledReader, .terminal95, .crimsonCourt, .blueprint, .vhsNight,
      .dark:
      true
    default: false
    }
  }
  public var isAvailableInSettings: Bool { self != .light && self != .dark }
  public static let settingsEntries = allCases.filter(\.isAvailableInSettings)
  public static func fromStorageValue(_ value: String?) -> ThemeMode {
    guard let value else { return .system }
    return allCases.first { textEquals($0.storageValue, value) } ?? .system
  }
}
