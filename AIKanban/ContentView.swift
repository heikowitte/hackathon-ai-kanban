//
//  ContentView.swift
//  AIKanban
//
//  Created by Heiko Witte on 25.02.26.
//

import AppKit
import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var themeStore: ThemeStore
    @Query(sort: \Board.name) private var boards: [Board]
    @State private var selectedBoardID: UUID?
    @State private var isShowingCreateBoardDialog = false
    @State private var newBoardName = ""
    @State private var selectedBoardFolderURL: URL?
    @State private var creationErrorMessage: String?
    @State private var boardActionErrorMessage: String?
    @State private var isShowingRenameBoardDialog = false
    @State private var boardBeingRenamedID: UUID?
    @State private var renameBoardName = ""
    @State private var isShowingDeleteBoardConfirmation = false
    @State private var boardPendingDeleteID: UUID?
    @State private var isShowingThemeSettingsDialog = false

    private var isCyberpunk: Bool {
        themeStore.selectedTheme == .cyberpunk
    }

    private var toolbarItemColor: Color {
        isCyberpunk ? themeStore.statusColor(for: .todo) : themeStore.textPrimary
    }

    private var toolbarBackground: LinearGradient {
        if isCyberpunk {
            return LinearGradient(
                colors: [
                    themeStore.color(for: .appBackgroundStart).opacity(0.96),
                    themeStore.statusColor(for: .done).opacity(0.18),
                    themeStore.color(for: .appBackgroundEnd).opacity(0.94)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }

        return LinearGradient(
            colors: [
                .white.opacity(0.72),
                themeStore.color(for: .appBackgroundStart).opacity(0.42),
                themeStore.color(for: .appBackgroundEnd).opacity(0.40)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedBoardID) {
                ForEach(boards) { board in
                    boardRow(for: board)
                        .tag(board.id)
                        .help(boardFolderHoverText(for: board))
                        .listRowBackground(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(boardAccent(for: board).opacity(0.12))
                        )
                        .contextMenu {
                            Button("Duplicate Board") {
                                duplicateBoard(board)
                            }
                            Button("Change Folder...") {
                                changeBoardFolder(board)
                            }
                            Button("Rename Board") {
                                beginRename(board)
                            }
                            Button("Delete Board", role: .destructive) {
                                beginDelete(board)
                            }
                        }
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .background(themeStore.sidebarBackground)
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            if let selectedBoard {
                KanbanBoardDetailView(
                    board: selectedBoard,
                    modelContext: modelContext
                )
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "rectangle.stack.badge.plus")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(themeStore.statusColor(for: .done))

                    Text("Select a board")
                        .font(KanbanTheme.displayFont(size: 34))
                        .foregroundStyle(themeStore.textPrimary)

                    Text("Create one to start moving tasks across your workflow.")
                        .font(.body)
                        .foregroundStyle(themeStore.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(themeStore.boardBackground)
            }
        }
        .background(themeStore.appBackground.ignoresSafeArea())
        .toolbar {
            ToolbarItem {
                Button {
                    isShowingCreateBoardDialog = true
                } label: {
                    Label("New Board", systemImage: "plus")
                        .foregroundStyle(toolbarItemColor)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isShowingThemeSettingsDialog = true
                } label: {
                    Image(systemName: "paintpalette")
                        .foregroundStyle(toolbarItemColor)
                }
                .help("Theme Settings")
            }
        }
        .tint(toolbarItemColor)
        .toolbarBackground(.visible, for: .windowToolbar)
        .toolbarBackground(toolbarBackground, for: .windowToolbar)
        .toolbarColorScheme(isCyberpunk ? .dark : .light, for: .windowToolbar)
        .sheet(isPresented: $isShowingThemeSettingsDialog) {
            ThemeSettingsDialogView()
                .presentationBackground(themeStore.dialogGradient)
        }
        .sheet(isPresented: $isShowingCreateBoardDialog) {
            NavigationStack {
                Form {
                    TextField("Board name", text: $newBoardName)

                    Section("Folder") {
                        Button("Choose Folder") {
                            pickBoardFolder()
                        }

                        Text(selectedBoardFolderURL?.path(percentEncoded: false) ?? "No folder selected")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .textSelection(.enabled)
                    }
                }
                .scrollContentBackground(.hidden)
                .background(themeStore.dialogGradient)
                .padding()
                .navigationTitle("Create Board")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            resetCreateBoardForm()
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Create") {
                            createBoard()
                        }
                        .disabled(!canCreateBoard)
                    }
                }
            }
            .background(themeStore.dialogGradient.ignoresSafeArea())
            .presentationBackground(themeStore.dialogGradient)
            .frame(minWidth: 500, minHeight: 220)
        }
        .sheet(isPresented: $isShowingRenameBoardDialog) {
            NavigationStack {
                Form {
                    TextField("Board name", text: $renameBoardName)
                }
                .scrollContentBackground(.hidden)
                .background(themeStore.dialogGradient)
                .padding()
                .navigationTitle("Rename Board")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            resetRenameBoardForm()
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            renameBoard()
                        }
                        .disabled(!canRenameBoard)
                    }
                }
            }
            .background(themeStore.dialogGradient.ignoresSafeArea())
            .presentationBackground(themeStore.dialogGradient)
            .frame(minWidth: 420, minHeight: 180)
        }
        .confirmationDialog(
            "Delete Board?",
            isPresented: $isShowingDeleteBoardConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete Board", role: .destructive) {
                deletePendingBoard()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently deletes the board and all its tasks.")
        }
        .alert("Could Not Create Board", isPresented: Binding(
            get: { creationErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    creationErrorMessage = nil
                }
            }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(creationErrorMessage ?? "Unknown error")
        }
        .alert("Board Action Failed", isPresented: Binding(
            get: { boardActionErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    boardActionErrorMessage = nil
                }
            }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(boardActionErrorMessage ?? "Unknown error")
        }
        .onAppear {
            if selectedBoardID == nil {
                selectedBoardID = boards.first?.id
            }
        }
        .onChange(of: boards.count) { _ in
            if selectedBoardID == nil || selectedBoard == nil {
                selectedBoardID = boards.first?.id
            }
        }
    }

    private var selectedBoard: Board? {
        boards.first(where: { $0.id == selectedBoardID })
    }

    private var canCreateBoard: Bool {
        !newBoardName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && selectedBoardFolderURL != nil
    }

    private var boardBeingRenamed: Board? {
        guard let boardBeingRenamedID else { return nil }
        return boards.first(where: { $0.id == boardBeingRenamedID })
    }

    private var canRenameBoard: Bool {
        let trimmedName = renameBoardName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let boardBeingRenamed else { return false }
        return !trimmedName.isEmpty && trimmedName != boardBeingRenamed.name
    }

    @ViewBuilder
    private func boardRow(for board: Board) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(boardAccent(for: board))
                .frame(width: 10, height: 10)
                .shadow(color: boardAccent(for: board).opacity(0.5), radius: 5)
                .padding(.top, 6)

            VStack(alignment: .leading, spacing: 4) {
                Text(board.name)
                    .font(KanbanTheme.displayFont(size: 19))
                    .foregroundStyle(themeStore.textPrimary)
                Text("\(board.tasks.count) task(s)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(themeStore.textSecondary)
            }
        }
        .padding(.vertical, 6)
    }

    private func boardAccent(for board: Board) -> Color {
        if let firstOpenTask = board.tasks.first(where: { $0.status != .done }) {
            return themeStore.statusColor(for: firstOpenTask.status)
        }
        return themeStore.statusColor(for: .done)
    }

    private func boardFolderHoverText(for board: Board) -> String {
        do {
            let (folderURL, isStale) = try resolveBoardFolderURL(for: board)
            let folderPath = folderURL.path(percentEncoded: false)
            if isStale {
                return "Folder: \(folderPath) (bookmark stale)"
            }
            return "Folder: \(folderPath)"
        } catch {
            return "Folder: Unavailable"
        }
    }

    private func resolveBoardFolderURL(for board: Board) throws -> (url: URL, isStale: Bool) {
        var isStale = false
        let folderURL = try URL(
            resolvingBookmarkData: board.folderBookmark,
            options: [.withSecurityScope, .withoutUI],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        )
        return (folderURL, isStale)
    }

    private func createBoard() {
        let trimmedName = newBoardName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, let selectedBoardFolderURL else { return }

        do {
            let bookmarkData = try selectedBoardFolderURL.bookmarkData(
                options: [.withSecurityScope],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )

            let createdBoard = try Board.create(
                name: trimmedName,
                folderBookmark: bookmarkData,
                modelContext: modelContext
            )
            selectedBoardID = createdBoard.id
            resetCreateBoardForm()
        } catch {
            creationErrorMessage = error.localizedDescription
        }
    }

    private func pickBoardFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Select Folder"

        if panel.runModal() == .OK {
            selectedBoardFolderURL = panel.url
            if newBoardName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let selectedFolderURL = panel.url {
                newBoardName = selectedFolderURL.lastPathComponent
            }
        }
    }

    private func resetCreateBoardForm() {
        newBoardName = ""
        selectedBoardFolderURL = nil
        isShowingCreateBoardDialog = false
    }

    private func beginRename(_ board: Board) {
        boardBeingRenamedID = board.id
        renameBoardName = board.name
        isShowingRenameBoardDialog = true
    }

    private func renameBoard() {
        guard let boardBeingRenamed else { return }

        do {
            _ = try Board.rename(
                boardBeingRenamed,
                to: renameBoardName,
                modelContext: modelContext
            )
            resetRenameBoardForm()
        } catch {
            boardActionErrorMessage = error.localizedDescription
        }
    }

    private func resetRenameBoardForm() {
        renameBoardName = ""
        boardBeingRenamedID = nil
        isShowingRenameBoardDialog = false
    }

    private func beginDelete(_ board: Board) {
        boardPendingDeleteID = board.id
        isShowingDeleteBoardConfirmation = true
    }

    private func duplicateBoard(_ board: Board) {
        do {
            let duplicatedBoard = try Board.duplicateTodoTasks(
                from: board,
                modelContext: modelContext
            )
            selectedBoardID = duplicatedBoard.id
        } catch {
            boardActionErrorMessage = error.localizedDescription
        }
    }

    private func changeBoardFolder(_ board: Board) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Select Folder"

        if let resolvedURL = try? resolveBoardFolderURL(for: board).url {
            panel.directoryURL = resolvedURL
        }

        guard panel.runModal() == .OK, let selectedURL = panel.url else { return }

        do {
            let bookmarkData = try selectedURL.bookmarkData(
                options: [.withSecurityScope],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            try Board.updateFolder(
                board,
                to: bookmarkData,
                modelContext: modelContext
            )
        } catch {
            boardActionErrorMessage = error.localizedDescription
        }
    }

    private func deletePendingBoard() {
        guard let boardPendingDeleteID else { return }
        guard let board = boards.first(where: { $0.id == boardPendingDeleteID }) else { return }

        let deletedSelectedBoard = selectedBoardID == board.id
        if deletedSelectedBoard {
            selectedBoardID = boards.first(where: { $0.id != board.id })?.id
        }

        do {
            try Board.delete(board, modelContext: modelContext)
        } catch {
            boardActionErrorMessage = error.localizedDescription
        }

        self.boardPendingDeleteID = nil
    }
}

#Preview {
    ContentView()
        .environmentObject(ThemeStore())
        .modelContainer(for: [Board.self, TaskItem.self, LogEntry.self], inMemory: true)
}
