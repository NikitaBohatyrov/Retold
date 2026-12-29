import SwiftUI

/// UIKit's page turn, which SwiftUI has no version of. Pages slide instead when the reader asked for less motion.
struct PageCurl<Page: View>: UIViewControllerRepresentable {
    let pageCount: Int
    @Binding var current: Int
    let isSpread: Bool
    let curls: Bool
    @ViewBuilder let page: (Int) -> Page

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIPageViewController {
        let spine: UIPageViewController.SpineLocation = isSpread ? .mid : .min
        // Sliding shows one page at a time, so a spread always curls.
        let controller = UIPageViewController(
            transitionStyle: curls || isSpread ? .pageCurl : .scroll, navigationOrientation: .horizontal,
            options: curls || isSpread ? [.spineLocation: spine.rawValue] : nil
        )
        controller.isDoubleSided = isSpread
        controller.dataSource = context.coordinator
        controller.delegate = context.coordinator
        // A tap plays a passage, so only a swipe turns the page.
        controller.gestureRecognizers.filter { $0 is UITapGestureRecognizer }.forEach { $0.isEnabled = false }
        let first = isSpread ? [current, current + 1] : [current]
        controller.setViewControllers(
            first.filter { $0 < pageCount }.map(context.coordinator.controller), direction: .forward, animated: false
        )
        return controller
    }

    func updateUIViewController(_ controller: UIPageViewController, context: Context) {
        context.coordinator.parent = self
    }

    final class PageHost: UIHostingController<Page> {
        let index: Int

        init(index: Int, page: Page) {
            self.index = index
            super.init(rootView: page)
            safeAreaRegions = []
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }
    }

    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        var parent: PageCurl

        init(_ parent: PageCurl) {
            self.parent = parent
        }

        func controller(at index: Int) -> UIViewController {
            PageHost(index: index, page: parent.page(index))
        }

        func pageViewController(
            _ controller: UIPageViewController, viewControllerBefore page: UIViewController
        ) -> UIViewController? {
            neighbour(of: page, by: -1)
        }

        func pageViewController(
            _ controller: UIPageViewController, viewControllerAfter page: UIViewController
        ) -> UIViewController? {
            neighbour(of: page, by: 1)
        }

        func pageViewController(
            _ controller: UIPageViewController, didFinishAnimating finished: Bool,
            previousViewControllers: [UIViewController], transitionCompleted completed: Bool
        ) {
            guard completed, let page = controller.viewControllers?.first as? PageHost else { return }
            parent.current = page.index
        }

        private func neighbour(of page: UIViewController, by step: Int) -> UIViewController? {
            guard let index = (page as? PageHost)?.index, (0..<parent.pageCount).contains(index + step) else { return nil }
            return controller(at: index + step)
        }
    }
}
