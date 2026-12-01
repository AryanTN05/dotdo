import CoreGraphics

/// Where the drop-down sits on screen. Pure functions, so they are tested without a window.
public enum PanelGeometry {
    /// A drop-down under a menu bar icon: centred below it, `gap` points down, kept on screen.
    /// The gap equals clamp's margin, so the panel doesn't jump when the menu bar meets the screen edge.
    public static func below(_ icon: CGRect, size: CGSize, in screen: CGRect, gap: CGFloat = 8) -> CGRect {
        let rect = CGRect(x: icon.midX - size.width / 2, y: icon.minY - gap - size.height, width: size.width, height: size.height)
        return clamp(rect, to: screen)
    }

    /// Moves `rect` the least needed to keep it `margin` inside `screen`.
    public static func clamp(_ rect: CGRect, to screen: CGRect, margin: CGFloat = 8) -> CGRect {
        let inner = screen.insetBy(dx: margin, dy: margin)
        let x = min(max(rect.minX, inner.minX), inner.maxX - rect.width)
        let y = min(max(rect.minY, inner.minY), inner.maxY - rect.height)
        return CGRect(x: x, y: y, width: rect.width, height: rect.height)
    }
}
