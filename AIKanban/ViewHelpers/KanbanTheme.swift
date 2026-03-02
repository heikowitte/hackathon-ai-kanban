import SwiftUI

enum KanbanTheme {
    static let cardCornerRadius: CGFloat = 14
    static let columnCornerRadius: CGFloat = 18
    private static let headlineFontName = "AvenirNextCondensed-Bold"

    static func displayFont(size: CGFloat) -> Font {
        .custom(headlineFontName, size: size)
    }

    static func columnFillGradient(for status: TaskStatus, theme: ThemeStore) -> LinearGradient {
        if theme.selectedTheme == .cyberpunk {
            return LinearGradient(
                colors: [
                    theme.color(for: .appBackgroundStart).opacity(0.94),
                    theme.color(for: .appBackgroundEnd).opacity(0.92),
                    theme.statusColor(for: status).opacity(0.24)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }

        return LinearGradient(
            colors: [
                .white.opacity(0.94),
                theme.statusColor(for: status).opacity(0.18)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
