import SwiftUI

struct ThemeSettingsDialogView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.dismiss) private var dismiss

    private let backgroundSlots: [ThemeColorSlot] = [
        .appBackgroundStart,
        .appBackgroundEnd,
        .textPrimary
    ]

    private let statusSlots: [ThemeColorSlot] = [
        .todo,
        .needsFeedback,
        .inProgress,
        .needsReview,
        .done
    ]

    private var isCyberpunk: Bool {
        themeStore.selectedTheme == .cyberpunk
    }

    private var dialogTextColor: Color {
        isCyberpunk ? .white : themeStore.textPrimary
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    presetSection
                    backgroundColorsSection
                    statusColorsSection
                    previewSection
                }
                .padding(20)
            }
            .background(themeStore.dialogGradient.ignoresSafeArea())
            .foregroundStyle(dialogTextColor)
            .navigationTitle("Theme Settings")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Reset Colors") {
                        themeStore.resetCurrentThemeOverrides()
                    }
                    .disabled(!themeStore.hasOverridesForCurrentTheme())
                }
            }
        }
        .frame(minWidth: 620, minHeight: 680)
    }

    private var presetSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Preset")
                .font(KanbanTheme.displayFont(size: 24))
                .foregroundStyle(themeStore.textPrimary)

            Picker("Theme", selection: $themeStore.selectedTheme) {
                ForEach(AppTheme.allCases) { theme in
                    Text(theme.displayName).tag(theme)
                }
            }
            .pickerStyle(.segmented)
            .tint(themeStore.statusColor(for: .todo))
            .environment(\.colorScheme, isCyberpunk ? .dark : .light)
        }
        .padding(14)
        .background(themeCard)
    }

    private var backgroundColorsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Background + Text")
                .font(KanbanTheme.displayFont(size: 24))
                .foregroundStyle(themeStore.textPrimary)

            ForEach(backgroundSlots, id: \.self) { slot in
                colorRow(for: slot)
            }
        }
        .padding(14)
        .background(themeCard)
    }

    private var statusColorsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Status Colors")
                .font(KanbanTheme.displayFont(size: 24))
                .foregroundStyle(themeStore.textPrimary)

            ForEach(statusSlots, id: \.self) { slot in
                colorRow(for: slot)
            }
        }
        .padding(14)
        .background(themeCard)
    }

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Preview")
                .font(KanbanTheme.displayFont(size: 24))
                .foregroundStyle(themeStore.textPrimary)

            HStack(spacing: 10) {
                ForEach(TaskStatus.orderedKanbanStates, id: \.self) { status in
                    VStack(alignment: .leading, spacing: 8) {
                        Label(status.displayTitle, systemImage: status.symbolName)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(themeStore.textPrimary)
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(themeStore.statusColor(for: status).opacity(0.25))
                            .frame(height: 56)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(themeStore.statusColor(for: status), lineWidth: 1)
                            )
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(themeStore.dialogGradient)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(themeStore.panelStrokeColor)
                            )
                    )
                }
            }
        }
        .padding(14)
        .background(themeCard)
    }

    @ViewBuilder
    private func colorRow(for slot: ThemeColorSlot) -> some View {
        HStack(spacing: 12) {
            Text(slot.displayTitle)
                .font(.body.weight(.semibold))
                .foregroundStyle(dialogTextColor)
            Spacer()
            ColorPicker("", selection: themeStore.binding(for: slot), supportsOpacity: false)
                .labelsHidden()
                .frame(width: 52)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(themeStore.dialogGradient)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(themeStore.panelStrokeColor)
        )
    }

    private var themeCard: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(
                isCyberpunk
                    ? AnyShapeStyle(Color.black.opacity(0.42))
                    : AnyShapeStyle(themeStore.dialogGradient)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(
                        isCyberpunk
                            ? AnyShapeStyle(Color.white.opacity(0.24))
                            : AnyShapeStyle(themeStore.panelStrokeColor)
                    )
            )
    }
}
