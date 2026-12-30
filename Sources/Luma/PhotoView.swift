import AppKit
import LumaKit

enum Backdrop: Int, CaseIterable {
    case checker, white, gray, black

    static let pattern: NSColor = {
        let image = NSImage(size:NSSize(width:24,height:24),flipped:false) { rect in
            rect.box(NSColor(0x353639))
            CGRect(x:0,y:0,width:12,height:12).box(NSColor(0x48494C))
            CGRect(x:12,y:12,width:12,height:12).box(NSColor(0x48494C))
            return true
        }
        return NSColor(patternImage:image)
    }()
    var color:NSColor {
        switch self {
        case .checker: return Self.pattern
        case .white: return .white
        case .gray: return NSColor(0x85868B)
        case .black: return .black
        }
    }
    var title:String { ["棋盘格","白色","灰色","黑色"][rawValue] }
}

final class PhotoView: Surface {
    let pipeline: Pipeline
    private(set) var url: URL?
    private(set) var photo: Frame?
    private(set) var camera = Camera()
    private(set) var failed = false
    private var loading: Operation?
    private var refinement: DispatchWorkItem?
    private var requestSize = 0
    private var budgetSize = 0
    private var previous: CGPoint?
    var active: () -> Void = {}
    var updated: () -> Void = {}
    var cameraMoved: (Camera) -> Void = { _ in }
    var picked: (URL, CGPoint) -> Void = { _,_ in }
    var picking = false { didSet { if oldValue != picking { window?.invalidateCursorRects(for:self) } } }
    var backdrop: Backdrop = .checker { didSet { needsDisplay = true } }
    var immersive = false { didSet { needsDisplay = true } }
    var info: ImageInfo? { photo?.info }
    var backing: CGFloat { window?.backingScaleFactor ?? 2 }
    var placement: Placement? { info.map { camera.layout(in: bounds, image: $0.size) } }
    var percent: CGFloat { (placement?.scale ?? 0) * backing * 100 }
    private var moving = false

    init(_ pipeline: Pipeline) {
        self.pipeline = pipeline
        super.init(frame:.zero)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
    }
    required init?(coder:NSCoder) { fatalError() }

    func present(_ next: URL?, reset: Bool = false) {
        guard url != next || reset else { return }
        loading?.cancel()
        refinement?.cancel()
        loading = nil
        refinement = nil
        camera = Camera()
        failed = false
        url = next
        requestSize = 0
        budgetSize = 0
        photo = next.flatMap { pipeline.proxy($0) }
        setAccessibilityLabel(next?.lastPathComponent)
        needsDisplay = true
        window?.invalidateCursorRects(for:self)
        if let next { fetch(next, limit: defaultLimit) }
    }

    private var defaultLimit: Int {
        let longest = max(bounds.width, bounds.height)
        return longest < 60 ? 2400 : min(3840, max(1024, Int(ceil(longest * backing / 256)) * 256))
    }

    private func fetch(_ target: URL, limit: Int) {
        if let f = photo, f.resolution >= min(f.info.longest, limit) {
            budgetSize = max(budgetSize,limit)
            return
        }
        guard limit > max(budgetSize, requestSize) else { return }
        loading?.cancel()
        requestSize = limit
        loading = pipeline.load(target, limit: limit) { [weak self] result in
            guard let self, self.url == target else { return }
            self.loading = nil
            self.requestSize = 0
            self.budgetSize = limit
            switch result {
            case .success(let f):
                self.photo = f
                self.failed = false
            case .failure:
                self.failed = self.photo == nil
            }
            self.needsDisplay = true
            self.window?.invalidateCursorRects(for:self)
            self.updated()
            self.scheduleRefine()
        }
    }

    private func scheduleRefine() {
        refinement?.cancel()
        guard let url, let info, let p = placement, !isHidden, !bounds.isEmpty else { return }
        let pixels = max(p.frame.width, p.frame.height) * backing
        let target = min(info.longest, Int(ceil(pixels / 384) * 384), 12288)
        guard target > max(budgetSize, requestSize), (photo?.resolution ?? 0) < target else { return }
        let job = DispatchWorkItem { [weak self] in self?.fetch(url,limit:target) }
        refinement = job
        DispatchQueue.main.asyncAfter(deadline:.now()+0.13, execute:job)
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsDisplay = true
        scheduleRefine()
    }
    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        scheduleRefine()
        updated()
    }
    override func draw(_ dirtyRect:NSRect) {
        bounds.box(immersive ? .black : Ink.canvas)
        guard let photo, let placement else {
            guard url != nil else { return }
            if failed {
                symbol("photo.badge.exclamationmark",bounds.centered(60,48).offsetBy(dx:0,dy:-35),34,Ink.faint)
                label("无法预览这张图片",bounds.centered(bounds.width,28).offsetBy(dx:0,dy:12),16,Ink.text,.medium,align:.center)
                label("文件可能损坏或系统不支持其格式",bounds.centered(bounds.width,24).offsetBy(dx:0,dy:42),13,Ink.secondary,align:.center)
            } else {
                label("正在打开…",bounds,14,Ink.secondary,.medium,align:.center)
            }
            return
        }
        var r = placement.frame
        if abs(placement.scale * backing - 1) < 0.001 {
            r.origin.x = (r.minX * backing).rounded() / backing
            r.origin.y = (r.minY * backing).rounded() / backing
        }
        if photo.info.alpha { r.intersection(bounds).box(backdrop.color) }
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        context.clip(to:bounds)
        context.translateBy(x:r.midX, y:r.midY)
        context.rotate(by: CGFloat(camera.turns) * .pi / 2)
        let w = camera.turns % 2 == 0 ? r.width : r.height
        let h = camera.turns % 2 == 0 ? r.height : r.width
        drawImage(photo.image,in:CGRect(x:-w/2,y:-h/2,width:w,height:h),pixelated:placement.scale*backing >= 3)
        context.restoreGState()
    }

    private func apply(_ notify: Bool = true) {
        needsDisplay = true
        scheduleRefine()
        if notify { cameraMoved(camera) }
        window?.invalidateCursorRects(for:self)
    }
    func match(_ other: Camera) { camera.match(other); apply(false) }
    func fit() { camera.fit(); apply() }
    func rotate() { camera.rotate(); apply() }

    func scale(_ multiple: CGFloat, at point: CGPoint? = nil) {
        guard let info else { return }
        camera.zoom(to:camera.factor*multiple, about:point ?? bounds.center, in:bounds, image:info.size)
        apply()
    }

    func original(at point: CGPoint? = nil) {
        guard let placement else { return }
        scale(1/(placement.scale*backing),at:point)
    }
    func zoomByStep(_ sign: Int) {
        let steps: [CGFloat] = [1,2,4,6.25,8.33,12.5,16.67,25,33.33,50,66.67,75,100,125,150,200,300,400,600,800,1200,1600,2400,3200]
        guard percent > 0 else { return }
        let target = sign > 0 ? steps.first(where: { $0 > percent+0.05 }) : steps.last(where: { $0 < percent-0.05 })
        if let target { scale(target/percent) }
    }

    private var canPan: Bool {
        guard let r = placement?.frame else { return false }
        return r.width > bounds.width + 0.1 || r.height > bounds.height + 0.1
    }

    override func resetCursorRects() {
        if picking { addCursorRect(bounds,cursor:.crosshair) }
        else if canPan { addCursorRect(bounds,cursor:moving ? .closedHand : .openHand) }
    }

    override func mouseDown(with event:NSEvent) {
        click(at:convert(event.locationInWindow,from:nil), count:event.clickCount)
    }

    func click(at point: CGPoint, count: Int) {
        active()
        if picking {
            if let url, let normalized = placement?.point(at:point) { picked(url,normalized) }
            return
        }
        if count == 2 {
            if abs(percent - 100) < 0.5 { fit() }
            else { original(at:point) }
            previous = nil
        } else if canPan {
            previous = point
            moving = true
            window?.invalidateCursorRects(for:self)
        }
    }

    override func mouseDragged(with event:NSEvent) {
        guard let previous, let info else { return }
        let p = convert(event.locationInWindow,from:nil)
        camera.move(CGPoint(x:p.x-previous.x, y:p.y-previous.y),in:bounds,image:info.size)
        self.previous = p
        apply()
    }
    override func mouseUp(with event:NSEvent) {
        previous = nil
        moving = false
        window?.invalidateCursorRects(for:self)
    }

    override func magnify(with event:NSEvent) {
        active()
        scale(max(0.1,1 + event.magnification), at:convert(event.locationInWindow, from:nil))
    }

    override func scrollWheel(with event:NSEvent) {
        if event.modifierFlags.contains(.command) {
            active()
            let power: CGFloat = event.hasPreciseScrollingDeltas ? 0.008 : 0.14
            scale(exp(max(-1, min(1, event.scrollingDeltaY*power))), at:convert(event.locationInWindow,from:nil))
        } else if canPan, let info {
            active()
            let factor: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 16
            camera.move(CGPoint(x:event.scrollingDeltaX*factor,y:event.scrollingDeltaY*factor),in:bounds,image:info.size)
            apply()
        } else { super.scrollWheel(with:event) }
    }
}
