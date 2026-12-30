import Foundation

public enum DisplayMode: Int, CaseIterable { case preview, grid, compare }

public struct Selection {
    public private(set) var mode: DisplayMode = .preview
    public private(set) var side = 0
    private var other = 0
    public var pair: [Int] {
        guard mode == .compare else { return current == nil ? [] : [index] }
        return side == 0 ? [index, other] : [other, index]
    }
    public private(set) var files: [URL] = []
    public private(set) var index = 0
    public var current: URL? { files.indices.contains(index) ? files[index] : nil }

    public init() {}

    public mutating func open(_ urls: [URL]) {
        self = Selection()
        files = urls
    }

    public mutating func expand(_ urls: [URL]) {
        let selected = current
        let secondary = mode == .compare ? files[other] : nil
        files = urls
        if let selected, let found = files.firstIndex(of: selected) {
            index = found
        } else {
            index = max(0, min(index, files.count - 1))
        }
        if let secondary {
            if files.count < 2 { show(.preview) }
            else if let found = files.firstIndex(of: secondary), found != index { other = found }
            else { other = adjacent }
        }
    }

    private var adjacent: Int { index + 1 < files.count ? index + 1 : index - 1 }

    public mutating func show(_ newMode: DisplayMode) {
        guard mode != newMode, newMode != .compare || files.count >= 2 else { return }
        mode = newMode
        side = 0
        other = mode == .compare ? adjacent : 0
    }

    public mutating func select(_ newIndex: Int) {
        guard files.indices.contains(newIndex) else { return }
        if mode == .compare, newIndex == other {
            other = index
            side = 1 - side
        }
        index = newIndex
    }

    public mutating func swap() {
        if mode == .compare { side = 1 - side }
    }

    public mutating func step(_ distance: Int) {
        var next = max(0, min(index + distance, files.count - 1))
        if mode == .compare && next == other { next += distance.signum() }
        select(next)
    }

    public var neighbors: [URL] {
        [-1, 1, -2, 2].compactMap { offset in
            let i = index + offset
            return files.indices.contains(i) ? files[i] : nil
        }
    }
}
