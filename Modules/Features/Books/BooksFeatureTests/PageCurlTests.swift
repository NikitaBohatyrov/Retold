import SwiftUI
import Testing
import UIKit
@testable import BooksFeature

struct PageCurlTests {
    @Test func aPageTheBookDoesNotHaveIsNotTurnedTo() {
        let curl = PageCurl(pageCount: 4, current: 0, isSpread: true, curls: true, onTurn: { _ in }) { Text("\($0)") }
        let coordinator = curl.makeCoordinator()
        let controller = UIPageViewController(
            transitionStyle: .pageCurl, navigationOrientation: .horizontal,
            options: [.spineLocation: UIPageViewController.SpineLocation.mid.rawValue]
        )
        controller.isDoubleSided = true
        coordinator.show(2, in: controller, animated: false)

        coordinator.show(6, in: controller, animated: false)

        #expect(coordinator.shown == 2)
        #expect(controller.viewControllers?.count == 2)
    }
}
