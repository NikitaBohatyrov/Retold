import SwiftUI

@main
struct RetoldApp: App {
    @State private var coordinator = AppCoordinator(container: .make())

    var body: some Scene {
        WindowGroup { RootView(coordinator: coordinator) }
    }
}
