import SwiftUI
import UIKit

/// Semantic REALFILM tokens matching reference/realfilm-screens.html and realfilm-screens-dark.html.
/// Automatically adapts between warm archival parchment (light) and warm darkroom charcoal (dark).
enum RFTheme {
    private static func dynamic(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    static let bg = dynamic(
        light: UIColor(red: 0xF5/255, green: 0xF1/255, blue: 0xE9/255, alpha: 1),
        dark:  UIColor(red: 0x14/255, green: 0x12/255, blue: 0x10/255, alpha: 1)
    )
    static let surface = dynamic(
        light: UIColor(red: 0xFD/255, green: 0xFB/255, blue: 0xF7/255, alpha: 1),
        dark:  UIColor(red: 0x1D/255, green: 0x1A/255, blue: 0x17/255, alpha: 1)
    )
    static let surface2 = dynamic(
        light: UIColor(red: 0xED/255, green: 0xE7/255, blue: 0xDB/255, alpha: 1),
        dark:  UIColor(red: 0x27/255, green: 0x23/255, blue: 0x1F/255, alpha: 1)
    )
    static let ink = dynamic(
        light: UIColor(red: 0x1B/255, green: 0x18/255, blue: 0x15/255, alpha: 1),
        dark:  UIColor(red: 0xF1/255, green: 0xEC/255, blue: 0xE3/255, alpha: 1)
    )
    static let ink2 = dynamic(
        light: UIColor(red: 0x4E/255, green: 0x47/255, blue: 0x3E/255, alpha: 1),
        dark:  UIColor(red: 0xBE/255, green: 0xB5/255, blue: 0xA8/255, alpha: 1)
    )
    static let ink3 = dynamic(
        light: UIColor(red: 0x69/255, green: 0x60/255, blue: 0x55/255, alpha: 1),
        dark:  UIColor(red: 0x9B/255, green: 0x92/255, blue: 0x85/255, alpha: 1)
    )
    static let border = dynamic(
        light: UIColor(red: 0xD9/255, green: 0xD1/255, blue: 0xC3/255, alpha: 1),
        dark:  UIColor(red: 0x37/255, green: 0x31/255, blue: 0x2B/255, alpha: 1)
    )
    static let accent = dynamic(
        light: UIColor(red: 0xA6/255, green: 0x3D/255, blue: 0x22/255, alpha: 1),
        dark:  UIColor(red: 0xDF/255, green: 0x6A/255, blue: 0x49/255, alpha: 1)
    )
    static let accentInk = dynamic(
        light: UIColor(red: 0xFD/255, green: 0xFB/255, blue: 0xF7/255, alpha: 1),
        dark:  UIColor(red: 0x16/255, green: 0x12/255, blue: 0x10/255, alpha: 1)
    )
    static let ok = dynamic(
        light: UIColor(red: 0x2E/255, green: 0x5D/255, blue: 0x46/255, alpha: 1),
        dark:  UIColor(red: 0x78/255, green: 0xB6/255, blue: 0x96/255, alpha: 1)
    )
    static let okBg = dynamic(
        light: UIColor(red: 0xE3/255, green: 0xED/255, blue: 0xE6/255, alpha: 1),
        dark:  UIColor(red: 0x1D/255, green: 0x2D/255, blue: 0x25/255, alpha: 1)
    )
    static let warn = dynamic(
        light: UIColor(red: 0x7A/255, green: 0x51/255, blue: 0x10/255, alpha: 1),
        dark:  UIColor(red: 0xDF/255, green: 0xB1/255, blue: 0x64/255, alpha: 1)
    )
    static let warnBg = dynamic(
        light: UIColor(red: 0xF3/255, green: 0xEB/255, blue: 0xDC/255, alpha: 1),
        dark:  UIColor(red: 0x2E/255, green: 0x25/255, blue: 0x17/255, alpha: 1)
    )
    static let err = dynamic(
        light: UIColor(red: 0x9E/255, green: 0x2A/255, blue: 0x20/255, alpha: 1),
        dark:  UIColor(red: 0xE8/255, green: 0x7B/255, blue: 0x70/255, alpha: 1)
    )
    static let wellBg = Color(red: 0x11/255, green: 0x0F/255, blue: 0x0D/255)
    static let wellSurface = Color(red: 0x1A/255, green: 0x17/255, blue: 0x14/255)
    static let wellInk = Color(red: 0xF1/255, green: 0xEC/255, blue: 0xE3/255)
    static let wellInk2 = Color(red: 0xBE/255, green: 0xB5/255, blue: 0xA8/255)
    static let wellBorder = Color(red: 0x30/255, green: 0x2B/255, blue: 0x25/255)

    // Radius lock matching DESIGN.md
    static let rSharp: CGFloat = 2
    static let rControl: CGFloat = 8
    static let rSheet: CGFloat = 14

    // Display serif font (system New York serif design scales natively with Dynamic Type!)
    static func displayFont(_ style: Font.TextStyle, weight: Font.Weight = .medium) -> Font {
        .system(style, design: .serif).weight(weight)
    }

    static func colorFromHex(_ hex: String) -> Color {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var rgb: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&rgb)
        let r = Double((rgb >> 16) & 0xFF) / 255.0
        let g = Double((rgb >> 8) & 0xFF) / 255.0
        let b = Double(rgb & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }
}

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Parchment"
        case .dark: return "Charcoal"
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
