import CoreGraphics

/// Computes target window frames.
///
/// All rectangles use the Accessibility coordinate space: the origin is the
/// top-left corner of the primary display and y grows downward. `screen` is
/// the usable area of a display (menu bar and Dock excluded).
public enum Layout {
    /// How far "Make Larger" / "Make Smaller" grow or shrink each edge.
    public static let resizeStep: CGFloat = 30
    /// "Make Smaller" will not shrink a window below this.
    public static let minimumSize = CGSize(width: 200, height: 120)
    /// Halves cycle through these widths when the shortcut is pressed repeatedly.
    public static let cycleFractions: [CGFloat] = [1.0 / 2.0, 2.0 / 3.0, 1.0 / 3.0]

    /// The frame `action` should give a window currently at `window`, or nil
    /// for actions that are not a pure geometry calculation (restore, display moves).
    public static func targetRect(
        for action: WindowAction,
        window: CGRect,
        screen: CGRect,
        gap: CGFloat = 0,
        allowCycling: Bool = true
    ) -> CGRect? {
        let portrait = screen.height > screen.width

        // A tile given as fractions of the screen. Gaps are applied so that the
        // space at screen edges and between neighbouring tiles is the same.
        func tile(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            let area = screen.insetBy(dx: gap / 2, dy: gap / 2)
            let rect = CGRect(
                x: area.minX + x * area.width,
                y: area.minY + y * area.height,
                width: w * area.width,
                height: h * area.height
            )
            return rounded(rect.insetBy(dx: gap / 2, dy: gap / 2))
        }

        // Pressing a half shortcut again on an already-snapped window moves on
        // to the next width: 1/2 -> 2/3 -> 1/3 -> 1/2.
        func cycled(_ make: (CGFloat) -> CGRect) -> CGRect {
            let candidates = cycleFractions.map(make)
            guard allowCycling,
                  let index = candidates.firstIndex(where: { approximatelyEqual($0, window) })
            else { return candidates[0] }
            return candidates[(index + 1) % candidates.count]
        }

        switch action {
        case .leftHalf: return cycled { tile(0, 0, $0, 1) }
        case .rightHalf: return cycled { tile(1 - $0, 0, $0, 1) }
        case .topHalf: return cycled { tile(0, 0, 1, $0) }
        case .bottomHalf: return cycled { tile(0, 1 - $0, 1, $0) }

        case .topLeft: return tile(0, 0, 0.5, 0.5)
        case .topRight: return tile(0.5, 0, 0.5, 0.5)
        case .bottomLeft: return tile(0, 0.5, 0.5, 0.5)
        case .bottomRight: return tile(0.5, 0.5, 0.5, 0.5)

        // Thirds run top-to-bottom on portrait displays.
        case .firstThird: return portrait ? tile(0, 0, 1, 1.0 / 3) : tile(0, 0, 1.0 / 3, 1)
        case .centerThird: return portrait ? tile(0, 1.0 / 3, 1, 1.0 / 3) : tile(1.0 / 3, 0, 1.0 / 3, 1)
        case .lastThird: return portrait ? tile(0, 2.0 / 3, 1, 1.0 / 3) : tile(2.0 / 3, 0, 1.0 / 3, 1)
        case .firstTwoThirds: return portrait ? tile(0, 0, 1, 2.0 / 3) : tile(0, 0, 2.0 / 3, 1)
        case .lastTwoThirds: return portrait ? tile(0, 1.0 / 3, 1, 2.0 / 3) : tile(1.0 / 3, 0, 2.0 / 3, 1)

        case .maximize: return tile(0, 0, 1, 1)
        case .almostMaximize: return tile(0.05, 0.05, 0.9, 0.9)
        case .maximizeHeight:
            let full = tile(0, 0, 1, 1)
            return rounded(CGRect(x: window.minX, y: full.minY, width: window.width, height: full.height))

        case .center:
            let size = CGSize(width: min(window.width, screen.width), height: min(window.height, screen.height))
            return rounded(CGRect(
                x: screen.midX - size.width / 2,
                y: screen.midY - size.height / 2,
                width: size.width,
                height: size.height
            ))

        case .larger:
            return clamp(window.insetBy(dx: -resizeStep, dy: -resizeStep), to: screen)

        case .smaller:
            let width = max(minimumSize.width, window.width - 2 * resizeStep)
            let height = max(minimumSize.height, window.height - 2 * resizeStep)
            let rect = CGRect(x: window.midX - width / 2, y: window.midY - height / 2, width: width, height: height)
            return clamp(rect, to: screen)

        case .restore, .nextDisplay, .previousDisplay:
            return nil
        }
    }

    /// Moves `window` from one display's usable area to another's, keeping its
    /// relative position and size.
    public static func move(_ window: CGRect, from source: CGRect, to destination: CGRect) -> CGRect {
        guard source.width > 0, source.height > 0 else { return clamp(window, to: destination) }
        let scaleX = destination.width / source.width
        let scaleY = destination.height / source.height
        let rect = CGRect(
            x: destination.minX + (window.minX - source.minX) * scaleX,
            y: destination.minY + (window.minY - source.minY) * scaleY,
            width: window.width * scaleX,
            height: window.height * scaleY
        )
        return clamp(rect, to: destination)
    }

    /// Shrinks `rect` to fit inside `bounds`, then slides it fully onto it.
    public static func clamp(_ rect: CGRect, to bounds: CGRect) -> CGRect {
        let width = min(rect.width, bounds.width)
        let height = min(rect.height, bounds.height)
        let x = min(max(rect.minX, bounds.minX), bounds.maxX - width)
        let y = min(max(rect.minY, bounds.minY), bounds.maxY - height)
        return rounded(CGRect(x: x, y: y, width: width, height: height))
    }

    public static func approximatelyEqual(_ a: CGRect, _ b: CGRect, tolerance: CGFloat = 4) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance
            && abs(a.width - b.width) <= tolerance && abs(a.height - b.height) <= tolerance
    }

    /// Rounds the edges (not the size) so adjacent tiles never overlap or leave a 1pt seam.
    static func rounded(_ rect: CGRect) -> CGRect {
        let minX = rect.minX.rounded(), minY = rect.minY.rounded()
        return CGRect(x: minX, y: minY, width: rect.maxX.rounded() - minX, height: rect.maxY.rounded() - minY)
    }
}
