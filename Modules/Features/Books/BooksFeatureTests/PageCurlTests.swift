import SwiftUI
import Testing
import UIKit
@testable import BooksFeature

struct PageCurlTests {
    @Test(arguments: [6, 3]) func aSpreadTheBookDoesNotHaveIsNotTurnedTo(page: Int) {
        let (coordinator, controller) = open(slides: false)
        coordinator.show(2, in: controller, animated: false)

        coordinator.show(page, in: controller, animated: false)

        #expect(coordinator.shown == 2)
        #expect(controller.viewControllers?.count == 2)
    }

    @Test func aSlidingSpreadMovesAsOne() throws {
        let (coordinator, controller) = open(slides: true)
        coordinator.show(2, in: controller, animated: false)
        let page = try #require(controller.viewControllers?.first)

        #expect(controller.viewControllers?.count == 1)
        #expect(coordinator.pageViewController(controller, viewControllerAfter: page) == nil)
        let before = coordinator.pageViewController(controller, viewControllerBefore: page)
        #expect((before as? PageCurl<Text>.PageHost)?.index == 0)
    }

    @Test func aTurnAskedForWhilePagesMoveWaitsForThem() throws {
        let (coordinator, controller) = open(slides: true)
        coordinator.show(0, in: controller, animated: false)
        let page = try #require(controller.viewControllers?.first)

        coordinator.pageViewController(controller, willTransitionTo: [page])
        coordinator.turn(to: 2, in: controller)
        #expect(coordinator.shown == 0)
        coordinator.pageViewController(
            controller, didFinishAnimating: true, previousViewControllers: [page], transitionCompleted: false
        )

        #expect(coordinator.shown == 2)
        #expect(!coordinator.isTurning)
    }

    private func open(slides: Bool) -> (PageCurl<Text>.Coordinator, UIPageViewController) {
        let curl = PageCurl(
            pageCount: 4, current: 0, isSpread: true, slides: slides, onTurn: { _ in },
            page: { Text(verbatim: "\($0)") }
        )
        let controller = UIPageViewController(
            transitionStyle: slides ? .scroll : .pageCurl, navigationOrientation: .horizontal,
            options: slides ? nil : [.spineLocation: UIPageViewController.SpineLocation.mid.rawValue]
        )
        controller.isDoubleSided = !slides
        return (curl.makeCoordinator(), controller)
    }
}
