import SwiftUI

/// UIKit's page turn, which SwiftUI has no version of. Pages slide instead when the reader asked for less motion.
struct PageCurl<Page: View>: UIViewControllerRepresentable {
    let pageCount: Int
    /// The page to show, or the left one of a spread. It is a value and not a binding, because a binding would tell the
    /// controller of an old layout about pages only the new one has.
    let current: Int
    let isSpread: Bool
    let slides: Bool
    let onTurn: (Int) -> Void
    @ViewBuilder let page: (Int) -> Page

    /// A curl has a controller for each page. A slide moves whole screens, so there a spread is one controller.
    private var pagesPerHost: Int { slides && isSpread ? 2 : 1 }
    private var hostsInView: Int { isSpread && !slides ? 2 : 1 }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIPageViewController {
        let spine: UIPageViewController.SpineLocation = isSpread ? .mid : .min
        let controller = UIPageViewController(
            transitionStyle: slides ? .scroll : .pageCurl, navigationOrientation: .horizontal,
            options: slides ? nil : [.spineLocation: spine.rawValue]
        )
        controller.isDoubleSided = isSpread && !slides
        controller.dataSource = context.coordinator
        controller.delegate = context.coordinator
        // A tap plays a passage, so only a swipe turns the page.
        controller.gestureRecognizers.filter { $0 is UITapGestureRecognizer }.forEach { $0.isEnabled = false }
        context.coordinator.show(current, in: controller, animated: false)
        return controller
    }

    func updateUIViewController(_ controller: UIPageViewController, context: Context) {
        context.coordinator.parent = self
        context.coordinator.refresh()
        context.coordinator.turn(to: current, in: controller)
    }

    static func dismantleUIViewController(_ controller: UIPageViewController, coordinator: Coordinator) {
        controller.delegate = nil
        controller.dataSource = nil
    }

    /// The pages of one controller, side by side.
    struct Sheet: View {
        let indices: Range<Int>
        let page: (Int) -> Page

        var body: some View {
            HStack(spacing: 0) {
                ForEach(indices, id: \.self) { page($0) }
            }
        }
    }

    final class PageHost: UIHostingController<Sheet> {
        let index: Int

        init(index: Int, sheet: Sheet) {
            self.index = index
            super.init(rootView: sheet)
            safeAreaRegions = []
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }
    }

    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        var parent: PageCurl
        /// The page the controller has in view, or the left one of a spread.
        private(set) var shown = 0
        /// A page is turning, by hand or not. UIKit may abort the app when another turn starts before it is done.
        private(set) var isTurning = false
        /// Where to go once the page has turned. Quick turns skip the pages in between.
        private var next: Int?
        /// Every page alive, in view or kept ready beside it.
        private let hosts = NSHashTable<PageHost>.weakObjects()

        init(_ parent: PageCurl) {
            self.parent = parent
        }

        /// Gives the pages what changed around them, such as a new cover photo or the marks of a finished draft.
        func refresh() {
            for host in hosts.allObjects { host.rootView = sheet(at: host.index) }
        }

        func turn(to index: Int, in controller: UIPageViewController) {
            if isTurning {
                next = index == shown ? nil : index
            } else if index != shown {
                // A slide keeps the old neighbours after an animated jump, and swiping would show them.
                show(index, in: controller, animated: !parent.slides)
            }
        }

        func show(_ index: Int, in controller: UIPageViewController, animated: Bool) {
            let indices = (0..<parent.hostsInView).map { index + $0 }
            // The controller aborts the app when it gets fewer pages than its spine needs, now or on a later swipe.
            guard indices.allSatisfy((0..<parent.pageCount).contains), !parent.isSpread || index.isMultiple(of: 2)
            else { return }
            let direction: UIPageViewController.NavigationDirection = index < shown ? .reverse : .forward
            shown = index
            isTurning = animated
            controller.setViewControllers(
                indices.map(host), direction: direction, animated: animated
            ) { [weak self, weak controller] _ in
                if animated, let controller { self?.finishTurning(in: controller) }
            }
        }

        private func finishTurning(in controller: UIPageViewController) {
            isTurning = false
            guard let next else { return }
            self.next = nil
            turn(to: next, in: controller)
        }

        func pageViewController(
            _ controller: UIPageViewController, willTransitionTo pages: [UIViewController]
        ) {
            isTurning = true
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
            if completed, let page = controller.viewControllers?.first as? PageHost {
                shown = page.index
                // Asked to go elsewhere meanwhile, the pages go there and this turn does not count.
                if next == nil { parent.onTurn(page.index) }
            }
            finishTurning(in: controller)
        }

        private func neighbour(of page: UIViewController, by step: Int) -> UIViewController? {
            guard let index = (page as? PageHost)?.index else { return nil }
            let next = index + step * parent.pagesPerHost
            return (0..<parent.pageCount).contains(next) ? host(at: next) : nil
        }

        private func host(at index: Int) -> UIViewController {
            let host = PageHost(index: index, sheet: sheet(at: index))
            hosts.add(host)
            return host
        }

        private func sheet(at index: Int) -> Sheet {
            Sheet(indices: index..<min(parent.pageCount, index + parent.pagesPerHost), page: parent.page)
        }
    }
}
