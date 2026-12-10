import SwiftUI
import UIKit

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Color {
    /// Color that switches between light and dark values with the interface style.
    init(light: UInt32, dark: UInt32) {
        self = Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

/// Semantic colors, mirrored from the Figma "Color" / "Color Dark" collections.
struct RenewPalette: Sendable {
    let bgScreen = Color(light: 0xF2F2F7, dark: 0x000000)
    let bgSurface = Color(light: 0xFFFFFF, dark: 0x1C1C1E)
    let bgSurfaceRaised = Color(light: 0xFFFFFF, dark: 0x2C2C2E)
    let bgFill = Color(light: 0xE5E5EA, dark: 0x3A3A3C)

    let textPrimary = Color(light: 0x000000, dark: 0xFFFFFF)
    let textSecondary = Color(light: 0x636366, dark: 0xAEAEB2)
    let textTertiary = Color(light: 0x8E8E93, dark: 0x636366)
    let textDisabled = Color(light: 0xAEAEB2, dark: 0x48484A)
    let textOnAccent = Color(light: 0xFFFFFF, dark: 0xFFFFFF)

    let borderDefault = Color(light: 0xE5E5EA, dark: 0x3A3A3C)

    let accent = Color(light: 0x5856D6, dark: 0x7D7AFF)
    let accentSubtle = Color(light: 0xEEEDFC, dark: 0x26254D)
    let danger = Color(light: 0xFF3B30, dark: 0xFF453A)
    let dangerSubtle = Color(light: 0xFFECEA, dark: 0x4A1A17)
    let success = Color(light: 0x34C759, dark: 0x30D158)
    let successSubtle = Color(light: 0xE8F8ED, dark: 0x12351C)
    let warning = Color(light: 0xFF9500, dark: 0xFF9F0A)
    let warningSubtle = Color(light: 0xFFF3E0, dark: 0x4A2E00)

    let categoryVideo = Color(light: 0xFF3B30, dark: 0xFF453A)
    let categoryMusic = Color(light: 0xFF2D55, dark: 0xFF375F)
    let categoryCloud = Color(light: 0x007AFF, dark: 0x0A84FF)
    let categorySoftware = Color(light: 0xAF52DE, dark: 0xBF5AF2)
    let categoryGames = Color(light: 0x34C759, dark: 0x30D158)
    let categoryNews = Color(light: 0xFF9500, dark: 0xFF9F0A)
    let categoryFitness = Color(light: 0x30B0C7, dark: 0x40C8E0)
    let categoryOther = Color(light: 0x8E8E93, dark: 0xAEAEB2)
}

extension Color {
    static let renew = RenewPalette()
}

extension SubscriptionCategory {
    var color: Color {
        switch self {
        case .video: Color.renew.categoryVideo
        case .music: Color.renew.categoryMusic
        case .cloud: Color.renew.categoryCloud
        case .software: Color.renew.categorySoftware
        case .games: Color.renew.categoryGames
        case .news: Color.renew.categoryNews
        case .fitness: Color.renew.categoryFitness
        case .other: Color.renew.categoryOther
        }
    }

    /// SF Symbol for the category tiles in the catalog.
    var symbol: String {
        switch self {
        case .video: "play.tv.fill"
        case .music: "music.note"
        case .cloud: "icloud.fill"
        case .software: "app.badge.fill"
        case .games: "gamecontroller.fill"
        case .news: "newspaper.fill"
        case .fitness: "figure.run"
        case .other: "square.grid.2x2.fill"
        }
    }
}
