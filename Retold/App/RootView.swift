import BooksFeature
import OnboardingFeature
import RecordingsFeature
import SwiftUI

struct RootView: View {
    @Bindable var coordinator: AppCoordinator

    var body: some View {
        if let onboarding = coordinator.onboarding {
            OnboardingFlowView(coordinator: onboarding)
        } else {
            tabs
        }
    }

    private var tabs: some View {
        TabView(selection: $coordinator.tab) {
            Tab("Recordings", systemImage: "waveform", value: .recordings) {
                RecordingsFlowView(coordinator: coordinator.recordings)
            }
            Tab("Books", systemImage: "books.vertical", value: .books) {
                BooksFlowView(coordinator: coordinator.books)
            }
        }
        .tabViewBottomAccessory(isEnabled: !coordinator.recordings.isSelecting) {
            Button("Record a story", systemImage: "mic.fill", action: coordinator.record)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // The bar keeps its height at every text size. A long press shows the words large.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge).accessibilityShowsLargeContentViewer()
        }
    }
}
