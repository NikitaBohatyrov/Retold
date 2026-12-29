import DesignSystem
import Publishing
import SwiftUI

/// The book, open. One page on a phone, two where there is room, as on an iPad or an unfolded iPhone.
struct ReaderView: View {
    @State private var viewModel: ReaderViewModel
    @ScaledMetric(relativeTo: .body) private var bodySize = 18
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(viewModel: ReaderViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        GeometryReader { proxy in
            let layout = layout(size: proxy.size, safeArea: proxy.safeAreaInsets)
            ZStack(alignment: .topLeading) {
                Color.page
                if let style = viewModel.style {
                    PageCurl(
                        pageCount: viewModel.pages.count, current: $viewModel.current, isSpread: viewModel.isSpread,
                        curls: !reduceMotion
                    ) { index in
                        ReaderPage(viewModel: viewModel, page: viewModel.pages[index], style: style)
                    }
                    // A page controller cannot change its spine, so a new layout opens a new one.
                    .id(viewModel.layoutID)
                }
                Button("Close", systemImage: "xmark", action: viewModel.close)
                    .labelStyle(.iconOnly).buttonStyle(.glass).controlSize(.large)
                    .padding(.top, proxy.safeAreaInsets.top).padding(.leading, Spacing.m)
            }
            .ignoresSafeArea()
            .task(id: layout) { await viewModel.layOut(style: layout.style, isSpread: layout.isSpread) }
        }
        .statusBarHidden()
    }

    private struct Layout: Equatable {
        let style: PageStyle
        let isSpread: Bool
    }

    private func layout(size: CGSize, safeArea: EdgeInsets) -> Layout {
        let full = CGSize(
            width: size.width + safeArea.leading + safeArea.trailing, height: size.height + safeArea.top + safeArea.bottom
        )
        let isSpread = full.width > full.height * 0.95 && full.width >= 700
        let page = CGSize(width: isSpread ? full.width / 2 : full.width, height: full.height)
        let insets = UIEdgeInsets(top: safeArea.top, left: 0, bottom: safeArea.bottom, right: 0)
        return Layout(style: .screen(size: page, safeArea: insets, bodySize: bodySize), isSpread: isSpread)
    }
}
