//
//  ContentView.swift
//  AIKanban
//
//  Created by Heiko Witte on 25.02.26.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Query(sort: \Board.name) private var boards: [Board]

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
        } detail: {
            Text("Kanban data model is ready. UI implementation is next.")
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Board.self, TaskItem.self, LogEntry.self], inMemory: true)
}
