import Foundation

/// The spacing of Apple's desktop widgets, measured on macOS 27.
/// A small widget is one cell; larger ones span cells and the gaps between them.
enum WidgetGrid {
    private static let cell: CGFloat = 164
    private static let gap: CGFloat = 16

    /// The width or height of a widget that is this many cells long.
    static func span(_ cells: Int) -> CGFloat {
        cell * CGFloat(cells) + gap * CGFloat(cells - 1)
    }

    /// The free grid position closest to `frame`, or nil if none fits in `area`.
    /// The grid lines up with the nearest widget, or with the top left of `area` when there are none.
    static func snap(_ frame: CGRect, to widgets: [CGRect], in area: CGRect) -> CGPoint? {
        let anchor = widgets.map(\.origin).min { distance($0, frame.origin) < distance($1, frame.origin) }
            ?? CGPoint(x: area.minX + gap, y: area.maxY - gap - cell)

        func positions(from start: CGFloat, low: CGFloat, high: CGFloat) -> StrideThrough<CGFloat> {
            let pitch = cell + gap
            return stride(from: start + ((low - start) / pitch).rounded(.up) * pitch, through: high, by: pitch)
        }

        let xs = positions(from: anchor.x, low: area.minX, high: area.maxX - frame.width)
        let ys = positions(from: anchor.y, low: area.minY, high: area.maxY - frame.height)
        return xs.flatMap { x in ys.map { y in CGPoint(x: x, y: y) } }
            .filter { spot in !widgets.contains { $0.intersects(CGRect(origin: spot, size: frame.size)) } }
            .min { distance($0, frame.origin) < distance($1, frame.origin) }
    }

    private static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }
}
