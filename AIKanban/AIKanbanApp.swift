//
//  AIKanbanApp.swift
//  AIKanban
//
//  Created by Heiko Witte on 25.02.26.
//

import SwiftUI
import SwiftData

@main
struct AIKanbanApp: App {
    @StateObject private var themeStore = ThemeStore()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Board.self,
            TaskItem.self,
            LogEntry.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(themeStore)
        }
        .modelContainer(sharedModelContainer)
    }
}
