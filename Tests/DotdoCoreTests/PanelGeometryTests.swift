import CoreGraphics
import Testing

@testable import DotdoCore

struct PanelGeometryTests {
    let screen = CGRect(x: 0, y: 0, width: 1512, height: 944)  // AppKit: y grows upwards
    let size = CGSize(width: 320, height: 400)

    @Test func pillTopRightOpensDownAndLeft() {
        let pill = CGRect(x: 1280, y: 880, width: 216, height: 40)
        let r = PanelGeometry.expanded(from: pill, size: size, in: screen)
        #expect(r.maxX == pill.maxX && r.maxY == pill.maxY)
    }

    @Test func pillBottomLeftOpensUpAndRight() {
        let pill = CGRect(x: 20, y: 20, width: 216, height: 40)
        let r = PanelGeometry.expanded(from: pill, size: size, in: screen)
        #expect(r.minX == pill.minX && r.minY == pill.minY)
    }

    @Test func clampKeepsTheWidgetOnScreen() {
        let offRight = CGRect(x: 1500, y: -50, width: 216, height: 40)
        let r = PanelGeometry.clamp(offRight, to: screen, margin: 8)
        #expect(r == CGRect(x: 1512 - 8 - 216, y: 8, width: 216, height: 40))
    }
}
