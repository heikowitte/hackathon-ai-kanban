import SwiftUI

enum KanbanTheme {
    static let cardCornerRadius: CGFloat = 14
    static let columnCornerRadius: CGFloat = 18
    private static let headlineFontName = "AvenirNextCondensed-Bold"

    static func displayFont(size: CGFloat) -> Font {
        .custom(headlineFontName, size: size)
    }

    static func columnFillGradient(for status: TaskStatus, theme: ThemeStore) -> LinearGradient {
        LinearGradient(
            colors: [
                .white.opacity(0.94),
                theme.statusColor(for: status).opacity(0.18)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
