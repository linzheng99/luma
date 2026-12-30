import Foundation

/// One document view, independent of directory length. Coordinates are flipped.
public struct Tiles {
    public let size: CGSize
    public let count: Int
    public let columns: Int
    public let cell: CGSize
    public let strip: Bool
    let gap, left, top: CGFloat

    public init(viewport: CGSize, count: Int, columns: Int?) {
        self.count = max(0, count)
        let width = max(1, viewport.width), height = max(1, viewport.height)
        if let n = columns {
            strip = false
            self.columns = max(1, n)
            gap = 10
            left = 18
            top = 18
            let w = max(12, (width - left * 2 - CGFloat(self.columns - 1) * gap) / CGFloat(self.columns))
            let rows = CGFloat(max(1, (self.count + self.columns - 1) / self.columns))
            cell = CGSize(width: w, height: (w * 2 / 3).rounded())
            size = CGSize(width: width, height: max(height, ceil(top * 2 + rows * (cell.height + gap) - gap)))
        } else {
            strip = true
            self.columns = max(1, self.count)
            gap = 6
            let w = min(114, max(80, floor((width - 36 - gap * 11) / 12)))
            let totalWidth = (w + gap) * CGFloat(self.count) - gap
            cell = CGSize(width: w, height: max(12, min(height - 14, round(w * 0.82))))
            top = max(5, floor((height - cell.height) / 2) - 3)
            left = max(18, floor((width - totalWidth) / 2))
            size = CGSize(width: max(width, totalWidth + 36), height: height)
        }
    }

    public func rect(_ index: Int) -> CGRect {
        CGRect(x: left + CGFloat(index % columns) * (cell.width + gap),
               y: top + CGFloat(index / columns) * (cell.height + gap), width: cell.width, height: cell.height)
    }

    public func index(at p: CGPoint) -> Int? {
        guard p.x >= left, p.y >= top else { return nil }
        let col = Int((p.x - left) / (cell.width + gap))
        let row = Int((p.y - top) / (cell.height + gap))
        let i = row * columns + col
        guard col < columns, i >= 0, i < count, rect(i).contains(p) else { return nil }
        return i
    }

    public func visible(_ view: CGRect) -> Range<Int> {
        guard !view.isEmpty, count > 0 else { return 0..<0 }
        let start = strip ? view.minX - left : view.minY - top
        let end = strip ? view.maxX - left : view.maxY - top
        let step = (strip ? cell.width : cell.height) + gap
        let n = strip ? 1 : columns
        let low = max(0, min(count, Int(floor(start / step)) * n))
        return low..<max(low, min(count, Int(ceil(end / step)) * n))
    }
}
