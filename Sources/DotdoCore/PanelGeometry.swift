import CoreGraphics

/// Where the widget sits on screen. Pure functions, so they are tested without a window.
public enum PanelGeometry {
    /// The expanded panel shares the pill's corner that points at the nearest screen corner,
    /// so it always opens towards the middle of the screen.
    public static func expanded(from pill: CGRect, size: CGSize, in screen: CGRect, margin: CGFloat = 8) -> CGRect {
        let x = pill.midX > screen.midX ? pill.maxX - size.width : pill.minX
        let y = pill.midY > screen.midY ? pill.maxY - size.height : pill.minY
        return clamp(CGRect(x: x, y: y, width: size.width, height: size.height), to: screen, margin: margin)
    }

    /// Moves `rect` the least needed to keep it `margin` inside `screen`.
    public static func clamp(_ rect: CGRect, to screen: CGRect, margin: CGFloat = 8) -> CGRect {
        let inner = screen.insetBy(dx: margin, dy: margin)
        let x = min(max(rect.minX, inner.minX), inner.maxX - rect.width)
        let y = min(max(rect.minY, inner.minY), inner.maxY - rect.height)
        return CGRect(x: x, y: y, width: rect.width, height: rect.height)
    }
}
