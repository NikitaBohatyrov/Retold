import SwiftUI

@main
struct RetoldApp: App {
    @State private var coordinator = AppCoordinator(container: .live())

    var body: some Scene {
        WindowGroup { RootView(coordinator: coordinator) }
    }
}
