import Navigation
import SwiftUI

public struct BooksFlowView: View {
    private let coordinator: BooksCoordinator

    public init(coordinator: BooksCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        @Bindable var router = coordinator.router
        NavigationStack(path: $router.path) {
            coordinator.root()
                .navigationDestination(for: BooksRoute.self) { coordinator.view(for: $0) }
        }
        .sheet(item: $router.sheet) { coordinator.view(for: $0) }
        .fullScreenCover(item: $router.cover) { coordinator.view(for: $0) }
    }
}
