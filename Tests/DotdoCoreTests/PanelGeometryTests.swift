import CoreGraphics
import Testing

@testable import DotdoCore

struct PanelGeometryTests {
    let screen = CGRect(x: 0, y: 0, width: 1512, height: 944)  // AppKit: y grows upwards
    let size = CGSize(width: 320, height: 400)

    @Test func dropDownSitsCentredUnderTheIcon() {
        let icon = CGRect(x: 900, y: 944, width: 60, height: 24)  // in the menu bar, above the visible area
        let r = PanelGeometry.below(icon, size: size, in: screen)
        #expect(r.midX == icon.midX)
        #expect(r.maxY == icon.minY - 8)
    }

    @Test func dropDownNearTheRightEdgeStaysOnScreen() {
        let icon = CGRect(x: 1480, y: 944, width: 30, height: 24)
        let r = PanelGeometry.below(icon, size: size, in: screen)
        #expect(r.maxX == screen.maxX - 8)
    }

    @Test func clampKeepsTheWidgetOnScreen() {
        let offRight = CGRect(x: 1500, y: -50, width: 216, height: 40)
        let r = PanelGeometry.clamp(offRight, to: screen, margin: 8)
        #expect(r == CGRect(x: 1512 - 8 - 216, y: 8, width: 216, height: 40))
    }
}
