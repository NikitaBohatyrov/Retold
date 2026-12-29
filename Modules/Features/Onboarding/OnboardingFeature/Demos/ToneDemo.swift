import DesignSystem
import SwiftUI

/// A page to retell, with the same choice the app gives: keep the change, or put the page back.
struct ToneDemo: View {
    @State private var kept = SampleTelling.faithful
    @State private var shown = SampleTelling.faithful

    var body: some View {
        VStack(spacing: Spacing.m) {
            SamplePage(title: SampleTelling.chapter, text: shown.text, isMarked: shown != kept) {
                if shown != kept { decision }
            }
            RowOrColumn(alignment: .center) {
                ForEach(SampleTelling.allCases) { tone in
                    Toggle(tone.name, isOn: .init(get: { shown == tone }, set: { if $0 { shown = tone } }))
                        .toggleStyle(.button).buttonStyle(.bordered).buttonBorderShape(.capsule)
                }
            }
        }
        .animation(Motion.layout, value: shown)
        .animation(Motion.layout, value: kept)
        .sensoryFeedback(.selection, trigger: shown)
    }

    private var decision: some View {
        RowOrColumn(alignment: .trailing) {
            Button("Put back") { shown = kept }.buttonStyle(.glass)
            Button("Keep") { kept = shown }.mainButton()
        }
    }
}
