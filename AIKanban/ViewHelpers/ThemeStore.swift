import AppKit
import Combine
import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case bubbleGum
    case cyberpunk
    case serious
    case blueYellow

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .bubbleGum:
            "Bubble Gum"
        case .cyberpunk:
            "Cyberpunk"
        case .serious:
            "Serious"
        case .blueYellow:
            "Blue & Yellow"
        }
    }

    var defaultColors: [ThemeColorSlot: RGBAColor] {
        switch self {
        case .bubbleGum:
            [
                .appBackgroundStart: RGBAColor(hex: "#FFF3D6"),
                .appBackgroundEnd: RGBAColor(hex: "#FFD2E1"),
                .textPrimary: RGBAColor(hex: "#1A1A1A"),
                .todo: RGBAColor(hex: "#00A6FB"),
                .needsFeedback: RGBAColor(hex: "#F15BB5"),
                .inProgress: RGBAColor(hex: "#00C49A"),
                .needsReview: RGBAColor(hex: "#FF9F1C"),
                .done: RGBAColor(hex: "#6C63FF")
            ]
        case .cyberpunk:
            [
                .appBackgroundStart: RGBAColor(hex: "#080012"),
                .appBackgroundEnd: RGBAColor(hex: "#1A0330"),
                .textPrimary: RGBAColor(hex: "#F9F7FF"),
                .todo: RGBAColor(hex: "#00F7FF"),
                .needsFeedback: RGBAColor(hex: "#FF1F8F"),
                .inProgress: RGBAColor(hex: "#39FF14"),
                .needsReview: RGBAColor(hex: "#FFE600"),
                .done: RGBAColor(hex: "#B026FF")
            ]
        case .serious:
            [
                .appBackgroundStart: RGBAColor(hex: "#E7ECF4"),
                .appBackgroundEnd: RGBAColor(hex: "#C8D2E2"),
                .textPrimary: RGBAColor(hex: "#10233E"),
                .todo: RGBAColor(hex: "#3568A8"),
                .needsFeedback: RGBAColor(hex: "#6B4E8E"),
                .inProgress: RGBAColor(hex: "#2D7A6D"),
                .needsReview: RGBAColor(hex: "#8A6A2F"),
                .done: RGBAColor(hex: "#294F83")
            ]
        case .blueYellow:
            [
                .appBackgroundStart: RGBAColor(hex: "#E7F2FF"),
                .appBackgroundEnd: RGBAColor(hex: "#FFF5BF"),
                .textPrimary: RGBAColor(hex: "#102A43"),
                .todo: RGBAColor(hex: "#147DF5"),
                .needsFeedback: RGBAColor(hex: "#2C55D8"),
                .inProgress: RGBAColor(hex: "#0B7285"),
                .needsReview: RGBAColor(hex: "#F4B400"),
                .done: RGBAColor(hex: "#FFCC00")
            ]
        }
    }
}

enum ThemeColorSlot: String, CaseIterable, Codable {
    case appBackgroundStart
    case appBackgroundEnd
    case textPrimary
    case todo
    case needsFeedback
    case inProgress
    case needsReview
    case done

    var displayTitle: String {
        switch self {
        case .appBackgroundStart:
            "Background Start"
        case .appBackgroundEnd:
            "Background End"
        case .textPrimary:
            "Primary Text"
        case .todo:
            "To Do"
        case .needsFeedback:
            "Needs Feedback"
        case .inProgress:
            "In Progress"
        case .needsReview:
            "Needs Review"
        case .done:
            "Done"
        }
    }
}

struct RGBAColor: Codable, Equatable {
    let red: Double
    let green: Double
    let blue: Double
    let opacity: Double

    init(red: Double, green: Double, blue: Double, opacity: Double = 1.0) {
        self.red = red
        self.green = green
        self.blue = blue
        self.opacity = opacity
    }

    init(color: Color) {
        let nsColor = NSColor(color)
        let converted = nsColor.usingColorSpace(.deviceRGB) ?? nsColor
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 1
        converted.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        self.init(red: Double(red), green: Double(green), blue: Double(blue), opacity: Double(alpha))
    }

    init(hex: String) {
        let trimmed = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard let value = UInt64(trimmed, radix: 16), trimmed.count == 6 else {
            self.init(red: 0, green: 0, blue: 0, opacity: 1)
            return
        }

        self.init(
            red: Double((value >> 16) & 0xFF) / 255.0,
            green: Double((value >> 8) & 0xFF) / 255.0,
            blue: Double(value & 0xFF) / 255.0,
            opacity: 1.0
        )
    }

    var swiftUIColor: Color {
        Color(red: red, green: green, blue: blue, opacity: opacity)
    }

    func isClose(to other: RGBAColor, tolerance: Double = 0.003) -> Bool {
        abs(red - other.red) <= tolerance
            && abs(green - other.green) <= tolerance
            && abs(blue - other.blue) <= tolerance
            && abs(opacity - other.opacity) <= tolerance
    }
}

@MainActor
final class ThemeStore: ObservableObject {
    @Published var selectedTheme: AppTheme {
        didSet {
            defaults.set(selectedTheme.rawValue, forKey: selectedThemeStorageKey)
        }
    }

    @Published private var overrides: [AppTheme: [ThemeColorSlot: RGBAColor]] {
        didSet {
            persistOverrides()
        }
    }

    private let defaults: UserDefaults
    private let selectedThemeStorageKey = "theme.selected"
    private let overridesStorageKey = "theme.overrides"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let storedTheme = defaults.string(forKey: selectedThemeStorageKey)
        let themeRawValue = (storedTheme == "neonStudio" ? AppTheme.bubbleGum.rawValue : storedTheme)
            ?? AppTheme.bubbleGum.rawValue
        self.selectedTheme = AppTheme(rawValue: themeRawValue) ?? .bubbleGum
        self.overrides = ThemeStore.loadOverrides(from: defaults, key: overridesStorageKey)
    }

    var appBackground: LinearGradient {
        LinearGradient(
            colors: [
                color(for: .appBackgroundStart),
                color(for: .appBackgroundEnd)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var sidebarBackground: LinearGradient {
        if selectedTheme == .cyberpunk {
            return LinearGradient(
                colors: [
                    color(for: .appBackgroundStart).opacity(0.94),
                    color(for: .appBackgroundEnd).opacity(0.92),
                    statusColor(for: .needsFeedback).opacity(0.12)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }

        return LinearGradient(
            colors: [
                .white.opacity(0.58),
                color(for: .appBackgroundStart).opacity(0.34),
                color(for: .appBackgroundEnd).opacity(0.36)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var boardBackground: LinearGradient {
        if selectedTheme == .cyberpunk {
            return LinearGradient(
                colors: [
                    color(for: .appBackgroundStart).opacity(0.98),
                    statusColor(for: .done).opacity(0.10),
                    color(for: .appBackgroundEnd).opacity(0.96)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }

        return LinearGradient(
            colors: [
                color(for: .appBackgroundStart).opacity(0.30),
                .white.opacity(0.16),
                color(for: .appBackgroundEnd).opacity(0.30)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var decorativeSpotA: Color {
        statusColor(for: .needsFeedback).opacity(selectedTheme == .cyberpunk ? 0.32 : 0.20)
    }

    var decorativeSpotB: Color {
        statusColor(for: .todo).opacity(selectedTheme == .cyberpunk ? 0.28 : 0.18)
    }

    var textPrimary: Color {
        color(for: .textPrimary)
    }

    var textSecondary: Color {
        textPrimary.opacity(0.66)
    }

    var dialogGradient: LinearGradient {
        if selectedTheme == .cyberpunk {
            return LinearGradient(
                colors: [
                    statusColor(for: .done).opacity(0.12),
                    color(for: .appBackgroundStart).opacity(0.90),
                    color(for: .appBackgroundEnd).opacity(0.86)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }

        return LinearGradient(
            colors: [
                .white.opacity(0.84),
                color(for: .appBackgroundStart).opacity(0.28),
                color(for: .appBackgroundEnd).opacity(0.30)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var panelStrokeColor: Color {
        textPrimary.opacity(selectedTheme == .cyberpunk ? 0.34 : 0.18)
    }

    func color(for slot: ThemeColorSlot, theme: AppTheme? = nil) -> Color {
        let resolvedTheme = theme ?? selectedTheme
        if let overrideColor = overrides[resolvedTheme]?[slot] {
            return overrideColor.swiftUIColor
        }
        return resolvedTheme.defaultColors[slot]?.swiftUIColor ?? .black
    }

    func statusColor(for status: TaskStatus) -> Color {
        color(for: status.themeColorSlot)
    }

    func setColor(_ color: Color, for slot: ThemeColorSlot) {
        let colorValue = RGBAColor(color: color)
        let defaultValue = selectedTheme.defaultColors[slot] ?? colorValue

        var themeOverrides = overrides[selectedTheme] ?? [:]
        if colorValue.isClose(to: defaultValue) {
            themeOverrides.removeValue(forKey: slot)
        } else {
            themeOverrides[slot] = colorValue
        }

        if themeOverrides.isEmpty {
            overrides.removeValue(forKey: selectedTheme)
        } else {
            overrides[selectedTheme] = themeOverrides
        }
    }

    func binding(for slot: ThemeColorSlot) -> Binding<Color> {
        Binding(
            get: { self.color(for: slot) },
            set: { self.setColor($0, for: slot) }
        )
    }

    func resetCurrentThemeOverrides() {
        overrides.removeValue(forKey: selectedTheme)
    }

    func hasOverridesForCurrentTheme() -> Bool {
        !(overrides[selectedTheme]?.isEmpty ?? true)
    }

    private func persistOverrides() {
        let payload = overrides.reduce(into: [String: [String: RGBAColor]]()) { partialResult, pair in
            let (theme, themeOverrides) = pair
            partialResult[theme.rawValue] = themeOverrides.reduce(into: [String: RGBAColor]()) { result, item in
                result[item.key.rawValue] = item.value
            }
        }

        if let data = try? JSONEncoder().encode(payload) {
            defaults.set(data, forKey: overridesStorageKey)
        }
    }

    private static func loadOverrides(from defaults: UserDefaults, key: String) -> [AppTheme: [ThemeColorSlot: RGBAColor]] {
        guard let data = defaults.data(forKey: key),
              let payload = try? JSONDecoder().decode([String: [String: RGBAColor]].self, from: data) else {
            return [:]
        }

        var mapped: [AppTheme: [ThemeColorSlot: RGBAColor]] = [:]
        for (themeRaw, themeOverrides) in payload {
            let normalizedThemeRaw = themeRaw == "neonStudio" ? AppTheme.bubbleGum.rawValue : themeRaw
            guard let theme = AppTheme(rawValue: normalizedThemeRaw) else { continue }
            var mappedOverrides: [ThemeColorSlot: RGBAColor] = [:]
            for (slotRaw, color) in themeOverrides {
                guard let slot = ThemeColorSlot(rawValue: slotRaw) else { continue }
                mappedOverrides[slot] = color
            }
            if !mappedOverrides.isEmpty {
                mapped[theme] = mappedOverrides
            }
        }

        return mapped
    }
}
