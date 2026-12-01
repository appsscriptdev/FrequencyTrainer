import SwiftUI

enum GameTheme {
    // MARK: - Game Typography (Avenir Next + Menlo Digital Readouts)

    static func heroTitle(size: CGFloat = 34) -> Font {
        .custom("AvenirNext-Heavy", size: size)
    }

    static func title(size: CGFloat = 22) -> Font {
        .custom("AvenirNext-Bold", size: size)
    }

    static func headline(size: CGFloat = 17) -> Font {
        .custom("AvenirNext-Bold", size: size)
    }

    static func subheadline(size: CGFloat = 14) -> Font {
        .custom("AvenirNext-DemiBold", size: size)
    }

    static func body(size: CGFloat = 13) -> Font {
        .custom("AvenirNext-Medium", size: size)
    }

    static func badge(size: CGFloat = 11) -> Font {
        .custom("AvenirNext-Heavy", size: size)
    }

    static func caption(size: CGFloat = 11) -> Font {
        .custom("AvenirNext-DemiBold", size: size)
    }

    static func hudLarge(size: CGFloat = 22) -> Font {
        .custom("Menlo-Bold", size: size)
    }

    static func hudMedium(size: CGFloat = 14) -> Font {
        .custom("Menlo-Bold", size: size)
    }

    static func hudSmall(size: CGFloat = 11) -> Font {
        .custom("Menlo-Regular", size: size)
    }

    // MARK: - Palette

    static let bgTop = Color(red: 0.04, green: 0.05, blue: 0.10)
    static let bgBottom = Color(red: 0.08, green: 0.09, blue: 0.16)
    static let cardFill = Color(red: 0.10, green: 0.12, blue: 0.20).opacity(0.85)
    static let neonCyan = Color(red: 0.15, green: 0.90, blue: 1.00)
    static let neonOrange = Color(red: 1.00, green: 0.58, blue: 0.12)
    static let neonGreen = Color(red: 0.18, green: 0.95, blue: 0.58)
    static let neonPink = Color(red: 1.00, green: 0.28, blue: 0.65)
    static let neonPurple = Color(red: 0.68, green: 0.40, blue: 1.00)

    static func tierColor(for level: Int) -> Color {
        switch level {
        case 1, 2: return neonCyan
        case 3, 4: return neonGreen
        case 5, 6, 7: return neonOrange
        default: return neonPink
        }
    }
}
