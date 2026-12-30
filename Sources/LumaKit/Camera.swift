import Foundation

public struct Placement {
    public let frame: CGRect
    public let scale: CGFloat
    public let turns: Int

    public func point(at location: CGPoint) -> CGPoint? {
        guard frame.width > 0, frame.height > 0, frame.contains(location) else { return nil }
        let x = min(CGFloat(1).nextDown, (location.x - frame.minX) / frame.width)
        let y = min(CGFloat(1).nextDown, (location.y - frame.minY) / frame.height)
        let u = min(CGFloat(1).nextDown, 1 - x), v = min(CGFloat(1).nextDown, 1 - y)
        switch turns {
        case 1: return CGPoint(x: y, y: u)
        case 2: return CGPoint(x: u, y: v)
        case 3: return CGPoint(x: v, y: x)
        default: return CGPoint(x: x, y: y)
        }
    }
}

public struct Camera {
    public private(set) var factor: CGFloat = 1
    public private(set) var turns = 0
    private var offset = CGPoint.zero
    public init() {}

    public mutating func fit() { factor = 1; offset = .zero }

    public mutating func rotate() { turns = (turns + 1) % 4; fit() }

    public mutating func match(_ camera: Camera) {
        factor = camera.factor
        offset = camera.offset
    }

    private func clamped(_ x: CGFloat, _ image: CGFloat, _ viewport: CGFloat) -> CGFloat {
        let maxDelta = max(0, (image - viewport) * 0.5)
        return max(-maxDelta, min(x, maxDelta))
    }

    public func layout(in view: CGRect, image: CGSize) -> Placement {
        let w = max(1, turns % 2 == 0 ? image.width : image.height)
        let h = max(1, turns % 2 == 0 ? image.height : image.width)
        let fit = min(max(1, view.width) / w, max(1, view.height) / h, 1)
        let scale = fit * factor
        let width = w * scale, height = h * scale
        let x = view.midX - width / 2 + clamped(offset.x * width, width, view.width)
        let y = view.midY - height / 2 + clamped(offset.y * height, height, view.height)
        return Placement(frame: CGRect(x: x, y: y, width: width, height: height), scale: scale, turns: turns)
    }

    public mutating func zoom(to newFactor: CGFloat, about anchor: CGPoint, in view: CGRect, image: CGSize) {
        guard newFactor.isFinite else { return }
        let before = layout(in: view, image: image).frame
        let ratio = CGPoint(x: (anchor.x - before.midX) / before.width, y: (anchor.y - before.midY) / before.height)
        factor = min(256, max(0.04, newFactor))
        let after = layout(in: view, image: image).frame
        offset.x = clamped(anchor.x - view.midX - ratio.x * after.width, after.width, view.width) / after.width
        offset.y = clamped(anchor.y - view.midY - ratio.y * after.height, after.height, view.height) / after.height
    }

    public mutating func move(_ delta: CGPoint, in view: CGRect, image: CGSize) {
        let r = layout(in: view, image: image).frame
        offset.x = clamped(r.midX - view.midX + delta.x, r.width, view.width) / r.width
        offset.y = clamped(r.midY - view.midY + delta.y, r.height, view.height) / r.height
    }
}
