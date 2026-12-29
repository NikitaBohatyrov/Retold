import SwiftUI

/// UIKit's page turn, which SwiftUI has no version of. Pages slide instead when the reader asked for less motion.
struct PageCurl<Page: View>: UIViewControllerRepresentable {
    let pageCount: Int
    /// The page to show, or the left one of a spread. It is a value and not a binding, because a binding would tell the
    /// controller of an old layout about pages only the new one has.
    let current: Int
    let isSpread: Bool
    let curls: Bool
    let onTurn: (Int) -> Void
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
        context.coordinator.show(current, in: controller, animated: false)
        return controller
    }

    func updateUIViewController(_ controller: UIPageViewController, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.shown != current {
            context.coordinator.show(current, in: controller, animated: true)
        }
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
        /// The page the controller has in view, or the left one of a spread.
        private(set) var shown = 0

        init(_ parent: PageCurl) {
            self.parent = parent
        }

        func controller(at index: Int) -> UIViewController {
            PageHost(index: index, page: parent.page(index))
        }

        func show(_ index: Int, in controller: UIPageViewController, animated: Bool) {
            let indices = parent.isSpread ? [index, index + 1] : [index]
            // The controller aborts the app when it gets fewer pages than its spine needs.
            guard indices.allSatisfy((0..<parent.pageCount).contains) else { return }
            let direction: UIPageViewController.NavigationDirection = index < shown ? .reverse : .forward
            shown = index
            controller.setViewControllers(
                indices.map(self.controller), direction: direction, animated: animated
            )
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
            shown = page.index
            parent.onTurn(page.index)
        }

        private func neighbour(of page: UIViewController, by step: Int) -> UIViewController? {
            guard let index = (page as? PageHost)?.index, (0..<parent.pageCount).contains(index + step) else { return nil }
            return controller(at: index + step)
        }
    }
}
