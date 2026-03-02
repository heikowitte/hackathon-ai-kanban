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
    @State private var isShowingAgentResponseDialog = false
    @State private var taskAwaitingAgentResponseID: UUID?
    @State private var agentResponseText = ""
    @State private var agentResponseErrorMessage: String?
    @State private var isShowingReviewDialog = false
    @State private var taskBeingReviewedID: UUID?
    @State private var reviewReprocessText = ""
    @State private var reviewActionErrorMessage: String?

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
        .sheet(isPresented: $isShowingAgentResponseDialog) {
            NavigationStack {
                Form {
                    if let taskAwaitingAgentResponse {
                        Section("Task") {
                            Text(taskAwaitingAgentResponse.title)
                        }
                    }

                    Section("Agent Question") {
                        ScrollView {
                            Text(agentQuestionForSelectedTask)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                        .frame(minHeight: 160)
                    }

                    Section("Your Response") {
                        TextEditor(text: $agentResponseText)
                            .frame(minHeight: 160)
                    }
                }
                .navigationTitle("Respond to Agent")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            resetAgentResponseForm()
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Send") {
                            sendAgentResponse()
                        }
                        .disabled(!canSendAgentResponse)
                    }
                }
            }
            .frame(minWidth: 620, minHeight: 420)
        }
        .sheet(isPresented: $isShowingReviewDialog) {
            NavigationStack {
                Form {
                    if let taskBeingReviewed {
                        Section("Task") {
                            Text(taskBeingReviewed.title)
                        }
                    }

                    Section("Agent Output") {
                        ScrollView {
                            Text(agentOutputForSelectedReviewTask)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                        .frame(minHeight: 180)
                    }

                    Section("Reprocess Request") {
                        TextEditor(text: $reviewReprocessText)
                            .frame(minHeight: 130)
                    }
                }
                .navigationTitle("Review Agent Output")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            resetReviewForm()
                        }
                    }
                    ToolbarItem(placement: .automatic) {
                        Button("Reprocess") {
                            reprocessReviewedTask()
                        }
                        .disabled(!canReprocessReviewedTask)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Approve") {
                            approveReviewedTask()
                        }
                        .disabled(!canApproveReviewedTask)
                    }
                }
            }
            .frame(minWidth: 680, minHeight: 460)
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
        .alert("Could Not Send Response", isPresented: Binding(
            get: { agentResponseErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    agentResponseErrorMessage = nil
                }
            }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(agentResponseErrorMessage ?? "Unknown error")
        }
        .alert("Could Not Complete Review Action", isPresented: Binding(
            get: { reviewActionErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    reviewActionErrorMessage = nil
                }
            }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(reviewActionErrorMessage ?? "Unknown error")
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
        .onTapGesture(count: 2) {
            switch task.status {
            case .needsFeedback:
                beginAgentResponse(for: task)
            case .needsReview:
                beginReview(for: task)
            default:
                break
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

    private var taskAwaitingAgentResponse: TaskItem? {
        guard let taskAwaitingAgentResponseID else { return nil }
        return board.tasks.first(where: { $0.id == taskAwaitingAgentResponseID })
    }

    private var canSendAgentResponse: Bool {
        guard let taskAwaitingAgentResponse else { return false }
        guard taskAwaitingAgentResponse.status == .needsFeedback else { return false }
        guard taskAwaitingAgentResponse.processIdentifier == nil else { return false }
        guard taskAwaitingAgentResponse.sessionId?.isEmpty == false else { return false }
        let trimmedResponse = agentResponseText.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmedResponse.isEmpty
    }

    private var agentQuestionForSelectedTask: String {
        guard let taskAwaitingAgentResponse else { return "No task selected." }
        return latestAgentQuestion(for: taskAwaitingAgentResponse)
    }

    private var taskBeingReviewed: TaskItem? {
        guard let taskBeingReviewedID else { return nil }
        return board.tasks.first(where: { $0.id == taskBeingReviewedID })
    }

    private var canReprocessReviewedTask: Bool {
        guard let taskBeingReviewed else { return false }
        guard taskBeingReviewed.status == .needsReview else { return false }
        guard taskBeingReviewed.processIdentifier == nil else { return false }
        guard taskBeingReviewed.sessionId?.isEmpty == false else { return false }
        let trimmedRequest = reviewReprocessText.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmedRequest.isEmpty
    }

    private var canApproveReviewedTask: Bool {
        let trimmedRequest = reviewReprocessText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedRequest.isEmpty
    }

    private var agentOutputForSelectedReviewTask: String {
        guard let taskBeingReviewed else { return "No task selected." }
        return latestAgentOutput(for: taskBeingReviewed)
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

    private func beginAgentResponse(for task: TaskItem) {
        guard task.status == .needsFeedback else { return }
        taskAwaitingAgentResponseID = task.id
        agentResponseText = ""
        isShowingAgentResponseDialog = true
    }

    private func beginReview(for task: TaskItem) {
        guard task.status == .needsReview else { return }
        taskBeingReviewedID = task.id
        reviewReprocessText = ""
        isShowingReviewDialog = true
    }

    private func sendAgentResponse() {
        guard let taskAwaitingAgentResponse else { return }
        let trimmedResponse = agentResponseText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedResponse.isEmpty else { return }

        do {
            let sent = try TaskExecutionAction.respondToAgent(
                trimmedResponse,
                taskID: taskAwaitingAgentResponse.id,
                in: board,
                modelContext: modelContext
            )

            if sent {
                resetAgentResponseForm()
            } else {
                agentResponseErrorMessage = "Unable to send the response for this task."
            }
        } catch {
            agentResponseErrorMessage = error.localizedDescription
        }
    }

    private func resetAgentResponseForm() {
        agentResponseText = ""
        taskAwaitingAgentResponseID = nil
        isShowingAgentResponseDialog = false
    }

    private func reprocessReviewedTask() {
        guard let taskBeingReviewed else { return }
        let trimmedRequest = reviewReprocessText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedRequest.isEmpty else { return }

        do {
            let requested = try TaskExecutionAction.requestChanges(
                trimmedRequest,
                taskID: taskBeingReviewed.id,
                in: board,
                modelContext: modelContext
            )

            if requested {
                resetReviewForm()
            } else {
                reviewActionErrorMessage = "Unable to reprocess this task."
            }
        } catch {
            reviewActionErrorMessage = error.localizedDescription
        }
    }

    private func approveReviewedTask() {
        guard let taskBeingReviewed else { return }

        do {
            let approved = try TaskItem.approve(taskBeingReviewed, modelContext: modelContext)
            if approved {
                resetReviewForm()
            } else {
                reviewActionErrorMessage = "Unable to move this task to done."
            }
        } catch {
            reviewActionErrorMessage = error.localizedDescription
        }
    }

    private func resetReviewForm() {
        reviewReprocessText = ""
        taskBeingReviewedID = nil
        isShowingReviewDialog = false
    }

    private func latestAgentQuestion(for task: TaskItem) -> String {
        let latestMessage = task.lastAgentMessage?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let latestMessage, !latestMessage.isEmpty {
            return latestMessage
        }

        let latestAgentLog = task.logs
            .filter { $0.role == .agent }
            .sorted { $0.timestamp > $1.timestamp }
            .first?.text
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if let latestAgentLog, !latestAgentLog.isEmpty {
            return latestAgentLog
        }

        return "The agent has not asked a question yet."
    }

    private func latestAgentOutput(for task: TaskItem) -> String {
        let latestMessage = task.lastAgentMessage?.trimmingCharacters(in: .whitespacesAndNewlines)
        let latestAgentLog = task.logs
            .filter { $0.role == .agent }
            .sorted { $0.timestamp > $1.timestamp }
            .first?.text
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if let latestMessage, !latestMessage.isEmpty,
           let latestAgentLog, !latestAgentLog.isEmpty {
            if latestMessage.contains(latestAgentLog) {
                return latestMessage
            }
            if latestAgentLog.contains(latestMessage) {
                return latestAgentLog
            }
            return "\(latestMessage)\n\n\(latestAgentLog)"
        }

        if let latestMessage, !latestMessage.isEmpty {
            return latestMessage
        }

        if let latestAgentLog, !latestAgentLog.isEmpty {
            return latestAgentLog
        }

        return "No agent output available."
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
