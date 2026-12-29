import Publishing
import SwiftUI

/// The room a book has on screen, and how its pages use it.
struct PageSpace: Equatable {
    /// What the pages are for: reading, or showing how they print.
    enum Purpose { case reading, printing }

    let size: CGSize
    let safeArea: EdgeInsets
    let bodySize: CGFloat
    let purpose: Purpose

    /// Two pages where they fit side by side, as on an unfolded iPhone Duo, an iPad or a phone on its side.
    var isSpread: Bool { size.width > size.height * 1.1 && size.width >= 640 }

    /// The part of the screen one page has.
    var cell: CGSize { CGSize(width: isSpread ? size.width / 2 : size.width, height: size.height) }

    var style: PageStyle {
        switch purpose {
        case .printing: .print
        case .reading:
            .screen(size: cell, safeArea: UIEdgeInsets(
                top: safeArea.top, left: 0, bottom: safeArea.bottom, right: 0
            ), bodySize: bodySize)
        }
    }

    /// How much an A5 page shrinks or grows to lie on the table with some room around it.
    var printScale: CGFloat {
        let room = CGSize(
            width: cell.width - 32, height: cell.height - safeArea.top - safeArea.bottom - 90
        )
        return max(0.1, min(room.width / PageStyle.print.size.width, room.height / PageStyle.print.size.height))
    }
}
