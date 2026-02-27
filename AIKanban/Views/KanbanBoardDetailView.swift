import SwiftData
import SwiftUI

struct KanbanBoardDetailView: View {
    let board: Board
    let modelContext: ModelContext
    @State private var isShowingAddTaskDialog = false
    @State private var newTaskTitle = ""
    @State private var newTaskPrompt = ""
    @State private var taskCreationErrorMessage: String?

    var body: some View {
        GeometryReader { geometry in
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(TaskStatus.orderedKanbanStates, id: \.self) { status in
                        kanbanColumn(for: status)
                            .frame(width: 280)
                            .frame(minHeight: geometry.size.height)
                    }
                }
                .padding()
            }
        }
        .navigationTitle(board.name)
        .sheet(isPresented: $isShowingAddTaskDialog) {
            NavigationStack {
                Form {
                    TextField("Title", text: $newTaskTitle)

                    Section("Prompt") {
                        TextEditor(text: $newTaskPrompt)
                            .frame(minHeight: 140)
                    }
                }
                .navigationTitle("New Task")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            resetAddTaskForm()
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Create") {
                            createTask()
                        }
                        .disabled(!canCreateTask)
                    }
                }
            }
            .frame(minWidth: 540, minHeight: 320)
        }
        .alert("Could Not Create Task", isPresented: Binding(
            get: { taskCreationErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    taskCreationErrorMessage = nil
                }
            }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(taskCreationErrorMessage ?? "Unknown error")
        }
    }

    @ViewBuilder
    private func kanbanColumn(for status: TaskStatus) -> some View {
        let tasks = tasks(for: status)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(status.displayTitle)
                    .font(.headline)
                Spacer()
                if status == .todo {
                    Button {
                        isShowingAddTaskDialog = true
                    } label: {
                        Label("Add Task", systemImage: "plus")
                            .labelStyle(.iconOnly)
                    }
                    .buttonStyle(.borderless)
                    .help("Add Task")
                }
                Text("\(tasks.count)")
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.quaternary)
                    .clipShape(Capsule())
            }

            if tasks.isEmpty {
                Text("No tasks")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
            } else {
                VStack(spacing: 8) {
                    ForEach(tasks) { task in
                        taskCard(task: task)
                    }
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding()
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .dropDestination(for: TaskDragPayload.self) { items, _ in
            return handleDrop(items: items, into: status)
        }
    }

    private func taskCard(task: TaskItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(task.title)
                .font(.subheadline.weight(.semibold))

            if let lastAgentMessage = task.lastAgentMessage, !lastAgentMessage.isEmpty {
                Text(lastAgentMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(.quaternary)
        )
        .draggable(TaskDragPayload(taskID: task.id, sourceStatus: task.status))
    }

    private func tasks(for status: TaskStatus) -> [TaskItem] {
        board.tasks
            .filter { $0.status == status }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    private func handleDrop(items: [TaskDragPayload], into targetStatus: TaskStatus) -> Bool {
        var acceptedAny = false

        for item in items {
            guard KanbanDropAction.canDrop(from: item.sourceStatus, to: targetStatus) else {
                continue
            }

            do {
                if try KanbanDropAction.applyDrop(
                    taskID: item.taskID,
                    to: targetStatus,
                    in: board,
                    modelContext: modelContext
                ) {
                    acceptedAny = true
                }
            } catch {
                return false
            }
        }

        return acceptedAny
    }

    private var canCreateTask: Bool {
        !newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        && !newTaskPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func createTask() {
        let title = newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let prompt = newTaskPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !prompt.isEmpty else { return }

        do {
            _ = try TaskItem.create(
                title: title,
                details: prompt,
                board: board,
                modelContext: modelContext
            )
            resetAddTaskForm()
        } catch {
            taskCreationErrorMessage = error.localizedDescription
        }
    }

    private func resetAddTaskForm() {
        newTaskTitle = ""
        newTaskPrompt = ""
        isShowingAddTaskDialog = false
    }
}
