import Navigation
import SwiftUI

public struct BooksFlowView: View {
    private let coordinator: BooksCoordinator
    /// Ties a cover on the shelf to the same book when it opens.
    @Namespace private var covers

    public init(coordinator: BooksCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        @Bindable var router = coordinator.router
        NavigationStack { coordinator.root(covers: covers) }
            .sheet(item: $router.sheet, onDismiss: coordinator.showNext) { coordinator.view(for: $0, covers: covers) }
            .fullScreenCover(item: $router.cover, onDismiss: coordinator.showNext) { route in
                overReader(coordinator.view(for: route, covers: covers))
            }
    }

    private func overReader(_ view: some View) -> some View {
        @Bindable var router = coordinator.readerRouter
        return view
            .sheet(item: $router.sheet) { coordinator.view(for: $0, covers: covers) }
            .fullScreenCover(item: $router.cover) { coordinator.view(for: $0, covers: covers) }
    }
}
