import YabaiUI

enum EpubSelectionHighlight {
    static let color = AppRGBA(red: 91.0 / 255, green: 134.0 / 255, blue: 196.0 / 255, alpha: 115.0 / 255)
    static let css = "rgba(91, 134, 196, 0.45)"
    static func over(_ page: AppRGBA) -> AppRGBA {
        let a = Float(color.alpha), backAlpha = Float(page.alpha)
        let alpha = a + backAlpha * (1 - a)
        func composite(_ front: Double, _ back: Double) -> Double {
            alpha == 0 ? 0 : Double((Float(front) * a + Float(back) * backAlpha * (1 - a)) / alpha)
        }
        return AppRGBA(red: composite(color.red, page.red), green: composite(color.green, page.green), blue: composite(color.blue, page.blue), alpha: Double(alpha))
    }
}
