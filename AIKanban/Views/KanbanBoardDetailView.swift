import SwiftData
import SwiftUI

struct KanbanBoardDetailView: View {
    let board: Board
    let modelContext: ModelContext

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
    }

    @ViewBuilder
    private func kanbanColumn(for status: TaskStatus) -> some View {
        let tasks = tasks(for: status)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(status.displayTitle)
                    .font(.headline)
                Spacer()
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
}
