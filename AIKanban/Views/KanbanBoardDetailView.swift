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
    @State private var agentResponseDialogSelection: TaskDialogSelection?
    @State private var agentResponseText = ""
    @State private var agentResponseErrorMessage: String?
    @State private var agentResponseDialogData: LoadedTaskDialogData?
    @State private var isLoadingAgentResponseDialogData = false
    @State private var agentResponseDialogLoadError: String?
    @State private var reviewDialogSelection: TaskDialogSelection?
    @State private var reviewReprocessText = ""
    @State private var reviewActionErrorMessage: String?
    @State private var reviewDialogData: LoadedTaskDialogData?
    @State private var isLoadingReviewDialogData = false
    @State private var reviewDialogLoadError: String?
    @State private var taskDetailsDialogSelection: TaskDialogSelection?
    @State private var taskDetailsDialogData: LoadedTaskDialogData?
    @State private var isLoadingTaskDetailsDialogData = false
    @State private var taskDetailsDialogLoadError: String?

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
        .sheet(item: $agentResponseDialogSelection) { selection in
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                    if isLoadingAgentResponseDialogData {
                        ProgressView("Loading task details...")
                            .frame(maxWidth: .infinity, alignment: .center)
                    } else if let agentResponseDialogLoadError {
                            dialogErrorCard(agentResponseDialogLoadError)
                    } else if let agentResponseDialogData {
                        taskContextSections(for: agentResponseDialogData)

                            dialogSection("Agent Question") {
                                selectableTextBlock(
                                    agentResponseDialogData.agentQuestionText ?? "The agent has not asked a question yet.",
                                    minHeight: 160
                                )
                            }

                            dialogSection("Your Response") {
                                responseEditor(text: $agentResponseText, minHeight: 160)
                            }
                        }
                    }
                }
                .padding(16)
                .navigationTitle("Respond to Agent")
                .task(id: selection.id) {
                    loadAgentResponseDialogData(for: selection.id)
                }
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
        .sheet(item: $reviewDialogSelection) { selection in
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                    if isLoadingReviewDialogData {
                        ProgressView("Loading task details...")
                            .frame(maxWidth: .infinity, alignment: .center)
                    } else if let reviewDialogLoadError {
                            dialogErrorCard(reviewDialogLoadError)
                    } else if let reviewDialogData {
                        taskContextSections(for: reviewDialogData)

                            dialogSection("Agent Output") {
                                selectableTextBlock(
                                    reviewDialogData.agentOutputText ?? "No agent output available.",
                                    minHeight: 180
                                )
                            }

                            dialogSection("Reprocess Request") {
                                responseEditor(text: $reviewReprocessText, minHeight: 130)
                            }
                        }
                    }
                }
                .padding(16)
                .navigationTitle("Review Agent Output")
                .task(id: selection.id) {
                    loadReviewDialogData(for: selection.id)
                }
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
        .sheet(item: $taskDetailsDialogSelection) { selection in
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                    if isLoadingTaskDetailsDialogData {
                        ProgressView("Loading task details...")
                            .frame(maxWidth: .infinity, alignment: .center)
                    } else if let taskDetailsDialogLoadError {
                            dialogErrorCard(taskDetailsDialogLoadError)
                    } else if let taskDetailsDialogData {
                        taskContextSections(for: taskDetailsDialogData)

                        if let lastAgentMessage = taskDetailsDialogData.latestAgentMessageText,
                           !lastAgentMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                dialogSection("Latest Agent Message") {
                                    selectableTextBlock(lastAgentMessage, minHeight: 140)
                                }
                            }
                        }
                    }
                }
                .padding(16)
                .navigationTitle("Task Details")
                .task(id: selection.id) {
                    loadTaskDetailsDialogData(for: selection.id)
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") {
                            resetTaskInspectionForm()
                        }
                    }
                }
            }
            .frame(minWidth: 640, minHeight: 420)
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
                beginTaskInspection(for: task)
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

    private var canSendAgentResponse: Bool {
        guard let agentResponseDialogData else { return false }
        guard agentResponseDialogData.status == .needsFeedback else { return false }
        guard !agentResponseDialogData.isProcessRunning else { return false }
        guard agentResponseDialogData.sessionId?.isEmpty == false else { return false }
        let trimmedResponse = agentResponseText.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmedResponse.isEmpty
    }

    private var canReprocessReviewedTask: Bool {
        guard let reviewDialogData else { return false }
        guard reviewDialogData.status == .needsReview else { return false }
        guard !reviewDialogData.isProcessRunning else { return false }
        guard reviewDialogData.sessionId?.isEmpty == false else { return false }
        let trimmedRequest = reviewReprocessText.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmedRequest.isEmpty
    }

    private var canApproveReviewedTask: Bool {
        guard reviewDialogData != nil else { return false }
        let trimmedRequest = reviewReprocessText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedRequest.isEmpty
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
        agentResponseDialogSelection = TaskDialogSelection(id: task.id)
        agentResponseDialogData = nil
        agentResponseDialogLoadError = nil
        agentResponseText = ""
    }

    private func beginReview(for task: TaskItem) {
        guard task.status == .needsReview else { return }
        reviewDialogSelection = TaskDialogSelection(id: task.id)
        reviewDialogData = nil
        reviewDialogLoadError = nil
        reviewReprocessText = ""
    }

    private func beginTaskInspection(for task: TaskItem) {
        taskDetailsDialogSelection = TaskDialogSelection(id: task.id)
        taskDetailsDialogData = nil
        taskDetailsDialogLoadError = nil
    }

    private func sendAgentResponse() {
        guard let selection = agentResponseDialogSelection else { return }
        guard let taskAwaitingAgentResponse = fetchTask(with: selection.id) else {
            agentResponseErrorMessage = "Unable to find this task."
            return
        }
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
        agentResponseDialogSelection = nil
        agentResponseDialogData = nil
        agentResponseDialogLoadError = nil
        isLoadingAgentResponseDialogData = false
    }

    private func reprocessReviewedTask() {
        guard let selection = reviewDialogSelection else { return }
        guard let taskBeingReviewed = fetchTask(with: selection.id) else {
            reviewActionErrorMessage = "Unable to find this task."
            return
        }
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
        guard let selection = reviewDialogSelection else { return }
        guard let taskBeingReviewed = fetchTask(with: selection.id) else {
            reviewActionErrorMessage = "Unable to find this task."
            return
        }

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
        reviewDialogSelection = nil
        reviewDialogData = nil
        reviewDialogLoadError = nil
        isLoadingReviewDialogData = false
    }

    private func resetTaskInspectionForm() {
        taskDetailsDialogSelection = nil
        taskDetailsDialogData = nil
        taskDetailsDialogLoadError = nil
        isLoadingTaskDetailsDialogData = false
    }

    private func loadAgentResponseDialogData(for taskID: UUID) {
        isLoadingAgentResponseDialogData = true
        agentResponseDialogLoadError = nil

        guard let task = fetchTask(with: taskID) else {
            agentResponseDialogData = nil
            agentResponseDialogLoadError = "Task no longer exists."
            isLoadingAgentResponseDialogData = false
            return
        }
        agentResponseDialogData = makeLoadedTaskDialogData(for: task)

        isLoadingAgentResponseDialogData = false
    }

    private func loadReviewDialogData(for taskID: UUID) {
        isLoadingReviewDialogData = true
        reviewDialogLoadError = nil

        guard let task = fetchTask(with: taskID) else {
            reviewDialogData = nil
            reviewDialogLoadError = "Task no longer exists."
            isLoadingReviewDialogData = false
            return
        }
        reviewDialogData = makeLoadedTaskDialogData(for: task)

        isLoadingReviewDialogData = false
    }

    private func loadTaskDetailsDialogData(for taskID: UUID) {
        isLoadingTaskDetailsDialogData = true
        taskDetailsDialogLoadError = nil

        guard let task = fetchTask(with: taskID) else {
            taskDetailsDialogData = nil
            taskDetailsDialogLoadError = "Task no longer exists."
            isLoadingTaskDetailsDialogData = false
            return
        }
        taskDetailsDialogData = makeLoadedTaskDialogData(for: task)

        isLoadingTaskDetailsDialogData = false
    }

    private func fetchTask(with id: UUID) -> TaskItem? {
        let descriptor = FetchDescriptor<TaskItem>(
            predicate: #Predicate<TaskItem> { task in
                task.id == id
            }
        )
        return try? modelContext.fetch(descriptor).first
    }

    private func makeLoadedTaskDialogData(for task: TaskItem) -> LoadedTaskDialogData {
        LoadedTaskDialogData(
            id: task.id,
            title: task.title,
            status: task.status,
            statusTitle: task.status.displayTitle,
            detailsText: formattedTaskDetails(for: task),
            latestAgentMessageText: normalizedText(task.lastAgentMessage),
            agentQuestionText: latestAgentQuestion(for: task),
            agentOutputText: latestAgentOutput(for: task),
            sessionId: task.sessionId,
            isProcessRunning: task.processIdentifier != nil
        )
    }

    private func normalizedText(_ text: String?) -> String? {
        guard let text else { return nil }
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return normalized.isEmpty ? nil : normalized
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

    @ViewBuilder
    private func taskContextSections(for task: LoadedTaskDialogData) -> some View {
        dialogSection("Task") {
            VStack(alignment: .leading, spacing: 10) {
                Text(task.title)
                    .font(.title3.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)

                Text(task.statusTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.quaternary)
                    .clipShape(Capsule())
            }
        }

        dialogSection("Initial Prompt / Details") {
            selectableTextBlock(task.detailsText, minHeight: 140)
        }
    }

    @ViewBuilder
    private func dialogSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)

            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.thinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(.quaternary)
        )
    }

    @ViewBuilder
    private func dialogErrorCard(_ text: String) -> some View {
        Text(text)
            .font(.body)
            .foregroundStyle(.red)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.red.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(.red.opacity(0.35))
            )
    }

    @ViewBuilder
    private func selectableTextBlock(
        _ text: String,
        minHeight: CGFloat
    ) -> some View {
        ScrollView {
            Text(text)
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .padding(10)
        }
        .frame(minHeight: minHeight, maxHeight: 280)
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(.quaternary)
        )
    }

    @ViewBuilder
    private func responseEditor(text: Binding<String>, minHeight: CGFloat) -> some View {
        TextEditor(text: text)
            .font(.body)
            .frame(minHeight: minHeight, maxHeight: 220)
            .padding(6)
            .background(.background)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(.quaternary)
            )
    }

    private func formattedTaskDetails(for task: TaskItem) -> String {
        let trimmedDetails = task.details.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedDetails.isEmpty {
            return "No details provided."
        }
        return trimmedDetails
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

private struct TaskDialogSelection: Identifiable {
    let id: UUID
}

private struct LoadedTaskDialogData: Identifiable {
    let id: UUID
    let title: String
    let status: TaskStatus
    let statusTitle: String
    let detailsText: String
    let latestAgentMessageText: String?
    let agentQuestionText: String?
    let agentOutputText: String?
    let sessionId: String?
    let isProcessRunning: Bool
}
