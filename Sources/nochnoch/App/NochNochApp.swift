import SwiftUI

@main
struct NochNochApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let coordinator = AppCoordinator.shared

    var body: some Scene {
        Settings {
            EmptyView()
                .frame(width: 1, height: 1)
        }
        .modelContainer(coordinator.modelContainer)
    }
}
