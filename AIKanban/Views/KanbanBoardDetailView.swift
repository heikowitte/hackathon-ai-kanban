import SwiftData
import SwiftUI

struct KanbanBoardDetailView: View {
    let board: Board
    let modelContext: ModelContext
    @State private var isShowingAddTaskDialog = false
    @State private var newTaskTitle = ""
    @State private var newTaskPrompt = ""
    @State private var isShowingEditTaskDialog = false
    @State private var taskBeingEditedID: UUID?
    @State private var editedTaskDetails = ""
    @State private var taskCreationErrorMessage: String?

    var body: some View {
        GeometryReader { geometry in
            let boardPadding: CGFloat = 16
            let columnBottomPadding: CGFloat = 20
            let columnHeight = max(220, geometry.size.height - (boardPadding * 2) - columnBottomPadding)

            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(TaskStatus.orderedKanbanStates, id: \.self) { status in
                        kanbanColumn(for: status)
                            .frame(width: 280)
                            .frame(height: columnHeight, alignment: .top)
                            .padding(.bottom, 20)
                    }
                }
                .padding(boardPadding)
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
        .sheet(isPresented: $isShowingEditTaskDialog) {
            NavigationStack {
                Form {
                    if let taskBeingEdited {
                        Section("Task") {
                            Text(taskBeingEdited.title)
                        }
                    }

                    Section("Details") {
                        TextEditor(text: $editedTaskDetails)
                            .frame(minHeight: 180)
                    }
                }
                .navigationTitle("Edit Task Details")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            resetEditTaskForm()
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            saveTaskDetailsEdit()
                        }
                        .disabled(!canSaveTaskDetails)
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

            ScrollView(.vertical) {
                if tasks.isEmpty {
                    Text("No tasks")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VStack(spacing: 8) {
                        ForEach(tasks) { task in
                            taskCard(task: task)
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .padding()
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .dropDestination(for: TaskDragPayload.self) { items, _ in
            return handleDrop(items: items, into: status)
        }
    }

    private func taskCard(task: TaskItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                Text(task.title)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if task.status == .todo {
                    Button {
                        beginEditTask(task)
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                    .buttonStyle(.borderless)
                    .help("Edit Task Details")
                }
            }

            if task.status == .todo && !task.details.isEmpty {
                Text(task.details)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }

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
        .contextMenu {
            Button("Duplicate") {
                cloneTaskInstructions(task)
            }
        }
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

    private var taskBeingEdited: TaskItem? {
        guard let taskBeingEditedID else { return nil }
        return board.tasks.first(where: { $0.id == taskBeingEditedID })
    }

    private var canSaveTaskDetails: Bool {
        guard let taskBeingEdited else { return false }
        guard taskBeingEdited.status == .todo else { return false }
        let trimmedDetails = editedTaskDetails.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmedDetails.isEmpty && trimmedDetails != taskBeingEdited.details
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

    private func beginEditTask(_ task: TaskItem) {
        guard task.status == .todo else { return }
        taskBeingEditedID = task.id
        editedTaskDetails = task.details
        isShowingEditTaskDialog = true
    }

    private func saveTaskDetailsEdit() {
        guard let taskBeingEdited else { return }

        do {
            _ = try TaskItem.updateDetails(
                editedTaskDetails,
                for: taskBeingEdited,
                modelContext: modelContext
            )
            resetEditTaskForm()
        } catch {
            taskCreationErrorMessage = error.localizedDescription
        }
    }

    private func resetEditTaskForm() {
        editedTaskDetails = ""
        taskBeingEditedID = nil
        isShowingEditTaskDialog = false
    }

    private func cloneTaskInstructions(_ task: TaskItem) {
        do {
            _ = try TaskItem.cloneInstructions(
                from: task,
                in: board,
                modelContext: modelContext
            )
        } catch {
            taskCreationErrorMessage = error.localizedDescription
        }
    }
}
