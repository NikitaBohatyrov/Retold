import SwiftUI

public struct OnboardingFlowView: View {
    @Bindable private var coordinator: OnboardingCoordinator

    public init(coordinator: OnboardingCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        OnboardingView(coordinator: coordinator)
            .sheet(isPresented: $coordinator.isConnecting) {
                NavigationStack { coordinator.connectAI { coordinator.isConnecting = false } }
            }
    }
}
