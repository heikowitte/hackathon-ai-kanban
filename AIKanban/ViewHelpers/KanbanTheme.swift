import SwiftUI

enum KanbanTheme {
    static let ink = Color(red: 0.10, green: 0.10, blue: 0.10)
    static let cardCornerRadius: CGFloat = 14
    static let columnCornerRadius: CGFloat = 18
    private static let headlineFontName = "AvenirNextCondensed-Bold"

    static var appBackground: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 1.0, green: 243.0 / 255.0, blue: 214.0 / 255.0),
                Color(red: 1.0, green: 210.0 / 255.0, blue: 225.0 / 255.0)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var sidebarBackground: LinearGradient {
        LinearGradient(
            colors: [
                .white.opacity(0.82),
                Color(red: 1.0, green: 244.0 / 255.0, blue: 226.0 / 255.0).opacity(0.88)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var boardBackground: LinearGradient {
        LinearGradient(
            colors: [
                .white.opacity(0.28),
                .white.opacity(0.12),
                Color(red: 1.0, green: 221.0 / 255.0, blue: 239.0 / 255.0).opacity(0.35)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var decorativeSpotA: Color {
        Color(red: 241.0 / 255.0, green: 91.0 / 255.0, blue: 181.0 / 255.0).opacity(0.16)
    }

    static var decorativeSpotB: Color {
        Color(red: 0.0, green: 166.0 / 255.0, blue: 251.0 / 255.0).opacity(0.14)
    }

    static func displayFont(size: CGFloat) -> Font {
        .custom(headlineFontName, size: size)
    }
}
