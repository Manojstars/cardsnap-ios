import SwiftUI

@main
struct CardSnapApp: App {
    @StateObject private var history = HistoryStore()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(history)
                .tint(DS.accent)
        }
    }
}
