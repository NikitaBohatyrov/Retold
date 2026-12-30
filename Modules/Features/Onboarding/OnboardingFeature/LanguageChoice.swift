import DesignSystem
import Library
import SwiftUI

/// The language of the stories, with what it takes to understand it.
struct LanguageChoice: View {
    @Bindable var speech: SpeechSetup

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Picker("Language", selection: $speech.language) {
                ForEach(speech.languages) { Text($0.name).tag($0.id) }
            }
            .pickerStyle(.menu).buttonStyle(.bordered).controlSize(.large)
            SpeechStatus(speech: speech)
        }
        .task(id: speech.language) { await speech.check() }
    }
}
