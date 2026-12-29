import RecordingsFeature
import SwiftUI

struct RootView: View {
    let coordinator: AppCoordinator

    var body: some View {
        RecordingsFlowView(coordinator: coordinator.recordings)
    }
}
