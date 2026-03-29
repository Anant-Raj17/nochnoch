import Foundation
import SwiftData

@MainActor
final class AppCoordinator {
    static let shared = AppCoordinator()

    let modelContainer: ModelContainer
    let panelState = PanelViewState()
    let weekState = WeekViewState()
    let workflow = TaskWorkflowController()

    private init() {
        let schema = Schema([
            TaskItem.self,
        ])

        do {
            modelContainer = try ModelContainer(for: schema)
        } catch {
            fatalError("Failed to create model container: \(error.localizedDescription)")
        }
    }
}
