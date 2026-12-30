import AppKit
import LumaKit

/// A single document view paints just the visible cells, even for very large folders.
final class Gallery: NSScrollView {
    let film: Film
    private var revealSelection = true
    private var columns: Int?
    private var lastSize = CGSize.zero
    private var lastCount = -1
    private var lastColumns: Int?

    init(_ pipeline: Pipeline) {
        film = Film(pipeline)
        super.init(frame:.zero)
        drawsBackground = false
        borderType = .noBorder
        scrollerStyle = .overlay
        autohidesScrollers = true
        hasVerticalScroller = false
        hasHorizontalScroller = false
        horizontalScrollElasticity = .none
        verticalScrollElasticity = .none
        automaticallyAdjustsContentInsets = false
        documentView = film
        contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector:#selector(scrolled), name:NSView.boundsDidChangeNotification, object:contentView)
        setAccessibilityLabel("图片缩略图")
    }
    required init?(coder:NSCoder) { fatalError() }

    @objc private func scrolled() {
        if !isHidden { film.trim() }
    }

    func reload(_ state: Selection) {
        film.state = state
        film.needsDisplay = true
        revealSelection = true
    }

    func place(_ rect: CGRect, columns newCount: Int?) {
        let hidden = rect.isEmpty
        if hidden {
            if !isHidden { isHidden = true; film.pipeline.keepThumbnails([]) }
            return
        }
        if isHidden { isHidden = false; revealSelection = true }
        if frame != rect { frame = rect }
        if columns != newCount {
            columns = newCount
            hasVerticalScroller = newCount != nil
            if newCount != nil { scrollerStyle = .overlay }
        }
        let view = contentSize
        if lastColumns != columns || lastSize != view || lastCount != film.state.files.count {
            let t = Tiles(viewport:view,count:film.state.files.count,columns:columns)
            film.tiles = t
            lastSize = view
            lastCount = t.count
            lastColumns = columns
            film.setFrameSize(t.size)
            film.needsDisplay = true
            revealSelection = true
        }
        guard revealSelection else { return }
        revealSelection = false
        if film.tiles.count > 0 {
            let target = film.tiles.rect(film.state.index).insetBy(dx:-5,dy:-5)
            film.scrollToVisible(target)
        }
        film.trim()
    }

    override func scrollWheel(with event:NSEvent) {
        if columns == nil, abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX) {
            let amount = event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 1 : 30)
            let last = max(0,film.bounds.width - contentView.bounds.width)
            let x = min(last,max(0,contentView.bounds.origin.x - amount))
            contentView.scroll(to:NSPoint(x:x,y:0))
            reflectScrolledClipView(contentView)
        } else { super.scrollWheel(with:event) }
    }
}

final class Film: Surface {
    let pipeline: Pipeline
    var state = Selection()
    var tiles = Tiles(viewport:.zero,count:0,columns:nil)
    var choose: (Int,Bool) -> Void = { _,_ in }
    init(_ pipeline: Pipeline) {
        self.pipeline = pipeline
        super.init(frame:.zero)
    }
    required init?(coder:NSCoder) { fatalError() }

    func trim() {
        let range = tiles.visible(visibleRect).clamped(to:state.files.indices)
        pipeline.keepThumbnails(Set(state.files[range]))
    }

    func pick(at point: CGPoint, clicks: Int) {
        if let index = tiles.index(at:point) { choose(index,clicks > 1 && !tiles.strip) }
    }
    override func mouseDown(with event:NSEvent) {
        pick(at:convert(event.locationInWindow,from:nil),clicks:event.clickCount)
    }

    override func draw(_ dirtyRect:NSRect) {
        bounds.box(tiles.strip ? Ink.bar : Ink.canvas)
        let shown = tiles.visible(visibleRect).clamped(to:state.files.indices)
        let budget = Int(sqrt(34.0*1024*1024/(4*Double(max(1,shown.count)))))
        let scale = window?.backingScaleFactor ?? 2
        let limit = tiles.strip ? 224 : max(64,min(840,budget,Int(ceil(tiles.cell.width*scale/32))*32))
        let pair = state.pair
        for i in shown {
            let area = tiles.rect(i)
            let clip = area.insetBy(dx:-3,dy:-3)
            guard dirtyRect.intersects(clip) else { continue }
            let file = state.files[i]
            let side = pair.firstIndex(of:i)
            let radius: CGFloat = tiles.strip ? 5 : 8
            let photo = side == nil ? area : area.insetBy(dx:2,dy:2)
            photo.box(Ink.well,radius)
            if let f = pipeline.thumb(file,limit:limit,ready:{ [weak self] in
                guard let self, self.state.files.indices.contains(i), self.state.files[i] == file else { return }
                self.setNeedsDisplay(self.tiles.rect(i).insetBy(dx:-3,dy:-3))
            }) {
                if f.info.alpha { photo.box(Backdrop.checker.color,radius) }
                drawImage(f.image,in:photo,fill:true,radius:radius)
            } else if pipeline.failed(file) {
                symbol("exclamationmark.triangle",photo,18,Ink.faint)
            }
            if let side {
                let color = pair.count < 2 || side == state.side ? Ink.mint : Ink.mint.withAlphaComponent(0.72)
                area.insetBy(dx:-0.5,dy:-0.5).border(color,radius+1,line:2.5)
                if pair.count == 2 {
                    let tag = CGRect(x:area.minX+5,y:area.minY+5,width:20,height:19)
                    tag.box(Ink.mint,4)
                    label(side == 0 ? "A" : "B",tag,12,Ink.dark,.bold,align:.center,sora:true)
                }
            }
        }
    }
}
