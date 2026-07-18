import SwiftData
import SwiftUI

@main
struct KannyCoachApp: App {
    private let modelContainer: ModelContainer

    init() {
        do {
            modelContainer = try ModelContainer(for: PlayerProgress.self, InstalledContentPack.self)
        } catch {
            fatalError("Unable to create the local progress store: \(error.localizedDescription)")
        }
    }

    var body: some Scene {
        WindowGroup {
            KannyCoachRootView()
        }
        .modelContainer(modelContainer)
    }
}
