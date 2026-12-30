import Navigation
import SwiftUI

public struct RecordingsFlowView: View {
    private let coordinator: RecordingsCoordinator

    public init(coordinator: RecordingsCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        @Bindable var router = coordinator.router
        NavigationStack(path: $router.path) {
            coordinator.root()
                .navigationDestination(for: RecordingsRoute.self) { coordinator.view(for: $0) }
        }
        .sheet(item: $router.sheet) { coordinator.view(for: $0) }
        .fullScreenCover(item: $router.cover) { coordinator.view(for: $0) }
    }
}
