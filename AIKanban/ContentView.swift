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
    @Query(sort: \Board.name) private var boards: [Board]
    @State private var isShowingCreateBoardDialog = false
    @State private var newBoardName = ""
    @State private var selectedBoardFolderURL: URL?
    @State private var creationErrorMessage: String?

    var body: some View {
        NavigationSplitView {
            List {
                ForEach(boards) { board in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(board.name)
                            .font(.headline)
                        Text("\(board.tasks.count) task(s)")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
            .toolbar {
                ToolbarItem {
                    Button {
                        isShowingCreateBoardDialog = true
                    } label: {
                        Label("New Board", systemImage: "plus")
                    }
                }
            }
        } detail: {
            Text("Kanban data model is ready. UI implementation is next.")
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
            .frame(minWidth: 500, minHeight: 220)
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
    }

    private var canCreateBoard: Bool {
        !newBoardName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && selectedBoardFolderURL != nil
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

            _ = try Board.create(
                name: trimmedName,
                folderBookmark: bookmarkData,
                modelContext: modelContext
            )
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
        }
    }

    private func resetCreateBoardForm() {
        newBoardName = ""
        selectedBoardFolderURL = nil
        isShowingCreateBoardDialog = false
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Board.self, TaskItem.self, LogEntry.self], inMemory: true)
}
