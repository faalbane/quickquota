import Foundation
import Testing
@testable import QuickQuota

struct CardPlacementTests {
    private let screen = CGRect(x: 0, y: 70, width: 1440, height: 805)
    private let size = CGSize(width: 380, height: 500)

    private func frame(beside anchor: CGRect) -> CGRect {
        let frame = CardPlacement.frame(of: size, beside: anchor, in: screen)
        #expect(screen.contains(frame))
        #expect(!frame.intersects(anchor))
        return frame
    }

    @Test func hangsUnderTheMenuBar() {
        let frame = frame(beside: CGRect(x: 900, y: 875, width: 60, height: 25))
        #expect(frame.midX == 930)
        #expect(frame.maxY == 867)
    }

    @Test func staysOnTheScreenAtItsEdge() {
        #expect(frame(beside: CGRect(x: 1400, y: 875, width: 40, height: 25)).maxX == 1432)
    }

    @Test func standsOnTilesInTheCorner() {
        let frame = frame(beside: CGRect(x: 1152, y: 82, width: 276, height: 80))
        #expect(frame.minY == 170)
        #expect(frame.maxX == 1432)
    }

    @Test func goesNextToAColumnThatLeavesNoRoomAbove() {
        #expect(frame(beside: CGRect(x: 1350, y: 300, width: 78, height: 284)).maxX == 1342)
        #expect(frame(beside: CGRect(x: 12, y: 300, width: 78, height: 284)).minX == 98)
    }
}
