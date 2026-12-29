import SwiftUI

/// Says that the changes could not be saved, on whichever of the chat's screens is on top.
struct SaveAlert: ViewModifier {
    @Bindable var viewModel: TalkViewModel
    let isOnTop: Bool

    func body(content: Content) -> some View {
        content.alert("Can't save this", isPresented: isOnTop ? $viewModel.isShowingSaveError : .constant(false)) {
        } message: {
            Text(viewModel.saveError)
        }
    }
}
