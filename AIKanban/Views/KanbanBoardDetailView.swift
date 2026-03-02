import SwiftData
import SwiftUI

struct KanbanBoardDetailView: View {
    let board: Board
    let modelContext: ModelContext
    @EnvironmentObject private var themeStore: ThemeStore
    @State private var isShowingAddTaskDialog = false
    @State private var addTaskDialogTab: DialogTab = .details
    @State private var newTaskTitle = ""
    @State private var newTaskPrompt = ""
    @State private var isShowingEditTaskDialog = false
    @State private var editTaskDialogTab: DialogTab = .details
    @State private var taskBeingEditedID: UUID?
    @State private var editedTaskTitle = ""
    @State private var editedTaskDetails = ""
    @State private var taskCreationErrorMessage: String?
    @State private var taskActionErrorMessage: String?
    @State private var isShowingDeleteTaskConfirmation = false
    @State private var taskPendingDeleteID: UUID?
    @State private var agentResponseDialogSelection: TaskDialogSelection?
    @State private var agentResponseDialogTab: DialogTab = .details
    @State private var agentResponseText = ""
    @State private var agentResponseErrorMessage: String?
    @State private var agentResponseDialogData: LoadedTaskDialogData?
    @State private var isLoadingAgentResponseDialogData = false
    @State private var agentResponseDialogLoadError: String?
    @State private var reviewDialogSelection: TaskDialogSelection?
    @State private var reviewDialogTab: DialogTab = .details
    @State private var reviewReprocessText = ""
    @State private var reviewActionErrorMessage: String?
    @State private var reviewDialogData: LoadedTaskDialogData?
    @State private var isLoadingReviewDialogData = false
    @State private var reviewDialogLoadError: String?
    @State private var taskDetailsDialogSelection: TaskDialogSelection?
    @State private var taskDetailsDialogTab: DialogTab = .details
    @State private var taskDetailsDialogData: LoadedTaskDialogData?
    @State private var isLoadingTaskDetailsDialogData = false
    @State private var taskDetailsDialogLoadError: String?
    @State private var draggedSourceStatus: TaskStatus?
    @State private var hoveredDropStatus: TaskStatus?

    var body: some View {
        ZStack {
            themeStore.boardBackground
                .ignoresSafeArea()

            Circle()
                .fill(themeStore.decorativeSpotA)
                .frame(width: 360, height: 360)
                .blur(radius: 3)
                .offset(x: -290, y: -180)

            Circle()
                .fill(themeStore.decorativeSpotB)
                .frame(width: 300, height: 300)
                .blur(radius: 3)
                .offset(x: 340, y: 200)

            GeometryReader { geometry in
                let boardPadding: CGFloat = 18
                let columnBottomPadding: CGFloat = 20
                let columnHeight = max(220, geometry.size.height - (boardPadding * 2) - columnBottomPadding)

                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 18) {
                        ForEach(TaskStatus.orderedKanbanStates, id: \.self) { status in
                            kanbanColumn(for: status)
                                .frame(width: 300)
                                .frame(height: columnHeight, alignment: .top)
                                .padding(.bottom, 20)
                        }
                    }
                    .padding(boardPadding)
                }
            }
        }
        .navigationTitle(board.name)
        .sheet(isPresented: $isShowingAddTaskDialog) {
            NavigationStack {
                VStack(spacing: 12) {
                    dialogTabPicker(selection: $addTaskDialogTab)

                    if addTaskDialogTab == .details {
                        Form {
                            TextField("Title", text: $newTaskTitle)

                            Section {
                                VStack(alignment: .leading, spacing: 8) {
                                    Label("Agent Prompt", systemImage: "text.bubble")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(themeStore.statusColor(for: .needsFeedback))

                                    ZStack(alignment: .topLeading) {
                                        if newTaskPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                            Text("Describe what you want the agent to build, fix, or review.")
                                                .font(.body)
                                                .foregroundStyle(themeStore.textSecondary)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 14)
                                        }

                                        TextEditor(text: $newTaskPrompt)
                                            .scrollContentBackground(.hidden)
                                            .frame(minHeight: 140)
                                    }

                                    Text("This instruction is sent to the agent when the task starts.")
                                        .font(.caption)
                                        .foregroundStyle(themeStore.textSecondary)
                                }
                            }
                        }
                    } else {
                        conversationHistoryView(
                            entries: [],
                            emptyMessage: "Conversation history appears after the agent starts working on this task."
                        )
                    }
                }
                .scrollContentBackground(.hidden)
                .background(themeStore.dialogGradient)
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
            .background(themeStore.dialogGradient.ignoresSafeArea())
            .presentationBackground(themeStore.dialogGradient)
            .frame(minWidth: 540, minHeight: 320)
        }
        .sheet(isPresented: $isShowingEditTaskDialog) {
            NavigationStack {
                VStack(spacing: 12) {
                    dialogTabPicker(selection: $editTaskDialogTab)

                    if editTaskDialogTab == .details {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 14) {
                                if taskBeingEdited != nil {
                                    dialogSection("Task Name") {
                                        taskNameEditor(text: $editedTaskTitle)
                                    }
                                }

                                dialogSection("Details") {
                                    responseEditor(text: $editedTaskDetails, minHeight: 180)
                                }
                            }
                            .padding(.horizontal, 2)
                        }
                    } else {
                        conversationHistoryView(
                            entries: taskBeingEditedConversationEntries,
                            emptyMessage: "No agent conversation history is available yet."
                        )
                    }
                }
                .padding(16)
                .scrollContentBackground(.hidden)
                .background(themeStore.dialogGradient)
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
            .background(themeStore.dialogGradient.ignoresSafeArea())
            .presentationBackground(themeStore.dialogGradient)
            .frame(minWidth: 540, minHeight: 320)
        }
        .sheet(item: $agentResponseDialogSelection) { selection in
            NavigationStack {
                VStack(spacing: 12) {
                    dialogTabPicker(selection: $agentResponseDialogTab)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            if isLoadingAgentResponseDialogData {
                                ProgressView("Loading task details...")
                                    .frame(maxWidth: .infinity, alignment: .center)
                            } else if let agentResponseDialogLoadError {
                                dialogErrorCard(agentResponseDialogLoadError)
                            } else if let agentResponseDialogData {
                                if agentResponseDialogTab == .details {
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
                                } else {
                                    conversationHistoryView(
                                        entries: agentResponseDialogData.conversationEntries,
                                        emptyMessage: "No conversation history is available for this task."
                                    )
                                }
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
            .background(themeStore.dialogGradient.ignoresSafeArea())
            .presentationBackground(themeStore.dialogGradient)
            .frame(minWidth: 620, minHeight: 420)
        }
        .sheet(item: $reviewDialogSelection) { selection in
            NavigationStack {
                VStack(spacing: 12) {
                    dialogTabPicker(selection: $reviewDialogTab)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            if isLoadingReviewDialogData {
                                ProgressView("Loading task details...")
                                    .frame(maxWidth: .infinity, alignment: .center)
                            } else if let reviewDialogLoadError {
                                dialogErrorCard(reviewDialogLoadError)
                            } else if let reviewDialogData {
                                if reviewDialogTab == .details {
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
                                } else {
                                    conversationHistoryView(
                                        entries: reviewDialogData.conversationEntries,
                                        emptyMessage: "No conversation history is available for this task."
                                    )
                                }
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
            .background(themeStore.dialogGradient.ignoresSafeArea())
            .presentationBackground(themeStore.dialogGradient)
            .frame(minWidth: 680, minHeight: 460)
        }
        .sheet(item: $taskDetailsDialogSelection) { selection in
            NavigationStack {
                VStack(spacing: 12) {
                    dialogTabPicker(selection: $taskDetailsDialogTab)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            if isLoadingTaskDetailsDialogData {
                                ProgressView("Loading task details...")
                                    .frame(maxWidth: .infinity, alignment: .center)
                            } else if let taskDetailsDialogLoadError {
                                dialogErrorCard(taskDetailsDialogLoadError)
                            } else if let taskDetailsDialogData {
                                if taskDetailsDialogTab == .details {
                                    taskContextSections(for: taskDetailsDialogData)

                                    if let lastAgentMessage = taskDetailsDialogData.latestAgentMessageText,
                                       !lastAgentMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                        dialogSection("Latest Agent Message") {
                                            selectableTextBlock(lastAgentMessage, minHeight: 140)
                                        }
                                    }
                                } else {
                                    conversationHistoryView(
                                        entries: taskDetailsDialogData.conversationEntries,
                                        emptyMessage: "No conversation history is available for this task."
                                    )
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
            .background(themeStore.dialogGradient.ignoresSafeArea())
            .presentationBackground(themeStore.dialogGradient)
            .frame(minWidth: 640, minHeight: 420)
        }
        .confirmationDialog(
            "Delete Task?",
            isPresented: $isShowingDeleteTaskConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete Task", role: .destructive) {
                deletePendingTask()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently deletes the task and its conversation history.")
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
        .alert("Task Action Failed", isPresented: Binding(
            get: { taskActionErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    taskActionErrorMessage = nil
                }
            }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(taskActionErrorMessage ?? "Unknown error")
        }
    }

    @ViewBuilder
    private func kanbanColumn(for status: TaskStatus) -> some View {
        let tasks = tasks(for: status)
        let statusColor = themeStore.statusColor(for: status)
        let isCyberpunk = themeStore.selectedTheme == .cyberpunk

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(status.displayTitle, systemImage: status.symbolName)
                    .font(KanbanTheme.displayFont(size: 24))
                    .foregroundStyle(isCyberpunk ? statusColor : themeStore.textPrimary)
                    .padding(.horizontal, isCyberpunk ? 10 : 0)
                    .padding(.vertical, isCyberpunk ? 6 : 0)
                    .background(
                        Capsule()
                            .fill(isCyberpunk ? Color.black.opacity(0.58) : .clear)
                    )
                    .overlay(
                        Capsule()
                            .stroke(isCyberpunk ? statusColor.opacity(0.72) : .clear, lineWidth: 1)
                    )
                Spacer()
                if status == .todo {
                    Button {
                        isShowingAddTaskDialog = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(isCyberpunk ? Color.black.opacity(0.82) : statusColor)
                            .padding(7)
                            .background(
                                (isCyberpunk ? statusColor.opacity(0.90) : statusColor.opacity(0.16)),
                                in: Circle()
                            )
                            .overlay(
                                Circle()
                                    .stroke(isCyberpunk ? statusColor.opacity(0.72) : .clear, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("Add Task")
                }
                Text("\(tasks.count)")
                    .font(.caption.weight(.black))
                    .foregroundStyle(statusColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(isCyberpunk ? Color.black.opacity(0.58) : statusColor.opacity(0.16), in: Capsule())
                    .overlay(
                        Capsule()
                            .stroke(isCyberpunk ? statusColor.opacity(0.72) : statusColor.opacity(0.24), lineWidth: 1)
                    )
            }

            ScrollView(.vertical) {
                if tasks.isEmpty {
                    Text("No tasks")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(themeStore.textSecondary)
                        .padding(.top, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VStack(spacing: 10) {
                        ForEach(tasks) { task in
                            taskCard(task: task)
                        }
                    }
                    .animation(.spring(response: 0.32, dampingFraction: 0.74), value: tasks.map(\.id))
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .padding(14)
        .background(KanbanTheme.columnFillGradient(for: status, theme: themeStore))
        .overlay(alignment: .top) {
            RoundedRectangle(cornerRadius: KanbanTheme.columnCornerRadius, style: .continuous)
                .fill(statusColor)
                .frame(height: 8)
                .padding(1)
        }
        .clipShape(RoundedRectangle(cornerRadius: KanbanTheme.columnCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: KanbanTheme.columnCornerRadius, style: .continuous)
                .stroke(statusColor.opacity(0.24), lineWidth: 1)
        )
        .shadow(color: statusColor.opacity(0.16), radius: 10, x: 0, y: 6)
        .dropDestination(for: TaskDragPayload.self) { items, _ in
            return handleDrop(items: items, into: status)
        } isTargeted: { isTargeted in
            if isTargeted {
                hoveredDropStatus = status
            } else if hoveredDropStatus == status {
                hoveredDropStatus = nil
            }
        }
    }

    private func taskCard(task: TaskItem) -> some View {
        taskCardSurface(task: task, isPreview: false)
            .contextMenu {
                Button("Duplicate") {
                    cloneTaskInstructions(task)
                }
                Button("Delete Task", role: .destructive) {
                    beginDeleteTask(task)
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
            .draggable(TaskDragPayload(taskID: task.id, sourceStatus: task.status)) {
                taskCardSurface(
                    task: task,
                    isPreview: true,
                    dragFeedback: dragFeedback(for: task.status)
                )
                    .frame(width: 260)
                    .scaleEffect(1.03)
                    .rotationEffect(.degrees(2))
                    .shadow(color: themeStore.statusColor(for: task.status).opacity(0.34), radius: 14, x: 0, y: 10)
            }
            .onLongPressGesture(minimumDuration: 0.08, maximumDistance: 24, pressing: { isPressing in
                if isPressing {
                    draggedSourceStatus = task.status
                } else if hoveredDropStatus == nil {
                    draggedSourceStatus = nil
                }
            }, perform: {})
            .transition(.move(edge: .top).combined(with: .opacity))
    }

    private func taskCardSurface(task: TaskItem, isPreview: Bool, dragFeedback: DragFeedback? = nil) -> some View {
        let statusColor = themeStore.statusColor(for: task.status)
        let cardFill: AnyShapeStyle
        if isPreview, let dragFeedback {
            switch dragFeedback {
            case .validDrop:
                cardFill = AnyShapeStyle(themeStore.statusColor(for: .inProgress).opacity(0.28))
            case .invalidDrop:
                cardFill = AnyShapeStyle(Color.red.opacity(0.24))
            }
        } else {
            cardFill = AnyShapeStyle(themeStore.dialogGradient)
        }

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                Text(task.title)
                    .font(KanbanTheme.displayFont(size: 20))
                    .foregroundStyle(themeStore.textPrimary)
                Spacer()
                if task.status == .todo && !isPreview {
                    Button {
                        beginEditTask(task)
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .foregroundStyle(statusColor)
                    }
                    .buttonStyle(.plain)
                    .help("Edit Task Details")
                }
            }

            taskStatusTag(for: task.status)

            if task.status == .todo && !task.details.isEmpty {
                Text(task.details)
                    .font(.caption)
                    .foregroundStyle(themeStore.textSecondary)
                    .lineLimit(3)
            }

            if let lastAgentMessage = task.lastAgentMessage, !lastAgentMessage.isEmpty {
                Text(lastAgentMessage)
                    .font(.caption)
                    .foregroundStyle(themeStore.textSecondary)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: KanbanTheme.cardCornerRadius, style: .continuous)
                .fill(cardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: KanbanTheme.cardCornerRadius, style: .continuous)
                .stroke(statusColor.opacity(0.35), lineWidth: 1)
        )
        .shadow(color: statusColor.opacity(0.16), radius: 8, x: 0, y: 4)
    }

    @ViewBuilder
    private func taskStatusTag(for status: TaskStatus) -> some View {
        let statusColor = themeStore.statusColor(for: status)

        HStack(spacing: 6) {
            Image(systemName: status.symbolName)
                .font(.caption.weight(.bold))
            Text(status.displayTitle)
                .font(.caption.weight(.bold))
        }
        .foregroundStyle(statusColor)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(statusColor.opacity(0.16), in: Capsule())
    }

    private func tasks(for status: TaskStatus) -> [TaskItem] {
        board.tasks
            .filter { $0.status == status }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    private func handleDrop(items: [TaskDragPayload], into targetStatus: TaskStatus) -> Bool {
        defer {
            hoveredDropStatus = nil
            draggedSourceStatus = nil
        }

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

    private func dragFeedback(for sourceStatus: TaskStatus) -> DragFeedback? {
        guard let hoveredDropStatus else { return nil }
        return KanbanDropAction.canDrop(from: sourceStatus, to: hoveredDropStatus) ? .validDrop : .invalidDrop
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
        let trimmedTitle = editedTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDetails = editedTaskDetails.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty, !trimmedDetails.isEmpty else { return false }
        return trimmedTitle != taskBeingEdited.title || trimmedDetails != taskBeingEdited.details
    }

    private var taskBeingEditedConversationEntries: [ConversationEntry] {
        guard let taskBeingEdited else { return [] }
        return conversationEntries(for: taskBeingEdited)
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
        addTaskDialogTab = .details
        isShowingAddTaskDialog = false
    }

    private func beginEditTask(_ task: TaskItem) {
        guard task.status == .todo else { return }
        taskBeingEditedID = task.id
        editedTaskTitle = task.title
        editedTaskDetails = task.details
        isShowingEditTaskDialog = true
    }

    private func saveTaskDetailsEdit() {
        guard let taskBeingEdited else { return }

        do {
            _ = try TaskItem.updateDraft(
                title: editedTaskTitle,
                details: editedTaskDetails,
                for: taskBeingEdited,
                modelContext: modelContext
            )
            resetEditTaskForm()
        } catch {
            taskCreationErrorMessage = error.localizedDescription
        }
    }

    private func resetEditTaskForm() {
        editedTaskTitle = ""
        editedTaskDetails = ""
        taskBeingEditedID = nil
        editTaskDialogTab = .details
        isShowingEditTaskDialog = false
    }

    private func beginAgentResponse(for task: TaskItem) {
        guard task.status == .needsFeedback else { return }
        agentResponseDialogSelection = TaskDialogSelection(id: task.id)
        agentResponseDialogTab = .details
        agentResponseDialogData = nil
        agentResponseDialogLoadError = nil
        agentResponseText = ""
    }

    private func beginReview(for task: TaskItem) {
        guard task.status == .needsReview else { return }
        reviewDialogSelection = TaskDialogSelection(id: task.id)
        reviewDialogTab = .details
        reviewDialogData = nil
        reviewDialogLoadError = nil
        reviewReprocessText = ""
    }

    private func beginTaskInspection(for task: TaskItem) {
        taskDetailsDialogSelection = TaskDialogSelection(id: task.id)
        taskDetailsDialogTab = .details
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
        agentResponseDialogTab = .details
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
        reviewDialogTab = .details
        reviewDialogData = nil
        reviewDialogLoadError = nil
        isLoadingReviewDialogData = false
    }

    private func resetTaskInspectionForm() {
        taskDetailsDialogSelection = nil
        taskDetailsDialogTab = .details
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
            conversationEntries: conversationEntries(for: task),
            sessionId: task.sessionId,
            isProcessRunning: task.processIdentifier != nil
        )
    }

    private func conversationEntries(for task: TaskItem) -> [ConversationEntry] {
        task.logs
            .sorted { $0.timestamp < $1.timestamp }
            .map { log in
                ConversationEntry(
                    id: log.id,
                    role: log.role,
                    text: log.text
                )
            }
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
                    .font(KanbanTheme.displayFont(size: 28))
                    .foregroundStyle(themeStore.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    Image(systemName: task.status.symbolName)
                        .font(.caption.weight(.bold))
                    Text(task.statusTitle)
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(themeStore.statusColor(for: task.status))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(themeStore.statusColor(for: task.status).opacity(0.16), in: Capsule())
            }
        }

        dialogSection("Initial Agent Prompt") {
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
                .font(KanbanTheme.displayFont(size: 24))
                .foregroundStyle(themeStore.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(themeStore.dialogGradient)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(themeStore.panelStrokeColor)
        )
    }

    @ViewBuilder
    private func dialogTabPicker(selection: Binding<DialogTab>) -> some View {
        let isCyberpunk = themeStore.selectedTheme == .cyberpunk
        Picker("", selection: selection) {
            ForEach(DialogTab.allCases) { tab in
                Text(tab.title).tag(tab)
            }
        }
        .pickerStyle(.segmented)
        .tint(themeStore.statusColor(for: .todo))
        .environment(\.colorScheme, isCyberpunk ? .dark : .light)
        .padding(.horizontal, 2)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isCyberpunk ? Color.black.opacity(0.45) : .clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isCyberpunk ? Color.white.opacity(0.22) : .clear, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func conversationHistoryView(entries: [ConversationEntry], emptyMessage: String) -> some View {
        ScrollView {
            if entries.isEmpty {
                Text(emptyMessage)
                    .font(.body)
                    .foregroundStyle(themeStore.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            } else {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(entries) { entry in
                        conversationBubble(for: entry)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    @ViewBuilder
    private func conversationBubble(for entry: ConversationEntry) -> some View {
        let isUserRole = entry.role == .user
        let fillColor = bubbleColor(for: entry.role).opacity(0.22)
        let strokeColor = bubbleColor(for: entry.role).opacity(0.44)

        HStack {
            if isUserRole { Spacer(minLength: 28) }

            VStack(alignment: .leading, spacing: 6) {
                Text(roleLabel(for: entry.role))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(bubbleColor(for: entry.role))

                Text(entry.text)
                    .font(.body)
                    .foregroundStyle(themeStore.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            .padding(12)
            .frame(maxWidth: 420, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(fillColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(strokeColor)
            )

            if !isUserRole { Spacer(minLength: 28) }
        }
    }

    private func bubbleColor(for role: LogRole) -> Color {
        switch role {
        case .user:
            themeStore.statusColor(for: .todo)
        case .agent:
            themeStore.statusColor(for: .needsFeedback)
        case .system:
            themeStore.textSecondary
        }
    }

    private func roleLabel(for role: LogRole) -> String {
        switch role {
        case .user:
            "You"
        case .agent:
            "Agent"
        case .system:
            "System"
        }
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
                .foregroundStyle(themeStore.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .padding(10)
        }
        .frame(minHeight: minHeight, maxHeight: 280)
        .background(themeStore.dialogGradient)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(themeStore.panelStrokeColor)
        )
    }

    @ViewBuilder
    private func responseEditor(text: Binding<String>, minHeight: CGFloat) -> some View {
        TextEditor(text: text)
            .font(.body)
            .foregroundStyle(themeStore.textPrimary)
            .scrollContentBackground(.hidden)
            .frame(minHeight: minHeight, maxHeight: 220)
            .padding(6)
            .background(themeStore.dialogGradient)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(themeStore.panelStrokeColor)
            )
    }

    @ViewBuilder
    private func taskNameEditor(text: Binding<String>) -> some View {
        TextField("Task name", text: text)
            .textFieldStyle(.plain)
            .font(.body.weight(.medium))
            .foregroundStyle(themeStore.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(themeStore.dialogGradient)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(themeStore.panelStrokeColor)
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

    private func beginDeleteTask(_ task: TaskItem) {
        taskPendingDeleteID = task.id
        isShowingDeleteTaskConfirmation = true
    }

    private func deletePendingTask() {
        guard let taskPendingDeleteID else { return }
        guard let task = board.tasks.first(where: { $0.id == taskPendingDeleteID }) else {
            self.taskPendingDeleteID = nil
            return
        }

        do {
            try TaskItem.delete(task, modelContext: modelContext)
            if taskBeingEditedID == taskPendingDeleteID {
                resetEditTaskForm()
            }
            if taskDetailsDialogSelection?.id == taskPendingDeleteID {
                resetTaskInspectionForm()
            }
            if agentResponseDialogSelection?.id == taskPendingDeleteID {
                resetAgentResponseForm()
            }
            if reviewDialogSelection?.id == taskPendingDeleteID {
                resetReviewForm()
            }
        } catch {
            taskActionErrorMessage = error.localizedDescription
        }

        self.taskPendingDeleteID = nil
    }
}

private enum DragFeedback {
    case validDrop
    case invalidDrop
}

private struct TaskDialogSelection: Identifiable {
    let id: UUID
}

private enum DialogTab: String, CaseIterable, Identifiable {
    case details
    case history

    var id: String { rawValue }

    var title: String {
        switch self {
        case .details:
            "Details"
        case .history:
            "History"
        }
    }
}

private struct ConversationEntry: Identifiable {
    let id: UUID
    let role: LogRole
    let text: String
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
    let conversationEntries: [ConversationEntry]
    let sessionId: String?
    let isProcessRunning: Bool
}
