import SwiftUI

enum Theme {
    // Faithful dark + anthracite + vibrant orange palette from design reference
    static let background = Color(red: 10/255, green: 10/255, blue: 12/255)         // #0A0A0C
    static let surface = Color(red: 22/255, green: 22/255, blue: 25/255)            // #161619
    static let surfaceElevated = Color(red: 30/255, green: 30/255, blue: 34/255)    // #1E1E22
    static let border = Color.white.opacity(0.08)

    static let accent = Color(red: 255/255, green: 106/255, blue: 0/255)            // #FF6A00
    static let accentLight = Color(red: 255/255, green: 138/255, blue: 51/255)      // #FF8A33
    static let accentDeep = Color(red: 214/255, green: 80/255, blue: 0/255)         // #D65000

    static let textPrimary = Color.white
    static let textSecondary = Color(white: 0.64)
    static let textTertiary = Color(white: 0.44)

    static let success = Color(red: 48/255, green: 209/255, blue: 88/255)
    static let warning = Color(red: 255/255, green: 159/255, blue: 10/255)
    static let danger = Color(red: 255/255, green: 69/255, blue: 58/255)

    static let heroGradient = LinearGradient(
        colors: [accentLight, accent, accentDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static func color(for status: StatusCategory) -> Color {
        switch status {
        case .pending: return warning
        case .onDelivery: return accent
        case .delivered: return success
        case .exception: return danger
        }
    }
}
