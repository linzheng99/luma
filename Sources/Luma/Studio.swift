import AppKit
import LumaKit

final class Studio: Panel {
    let browser = Browser()
    let favorites = Favorites()
    var sharing: NSSharingServicePicker?
    lazy var commands = Commands(self)
    var dragging = false { didSet { refresh() } }
    let pipeline = Pipeline()
    let gallery: Gallery
    let slider = NSSlider()
    var columns = 4
    var linked = true
    var immersive = false
    var inspecting = false
    var sampled: Pixel?
    var sampleStatus = "点击吸管取色"
    var sampleID = UUID()
    var clipboard: (String) -> Void = { value in
        let target = NSPasteboard.general
        target.clearContents()
        target.setString(value,forType:.string)
    }
    var copied = false
    var primary: PhotoView
    var secondary: PhotoView
    var state: Selection { browser.state }
    var active: PhotoView { state.side == 1 ? secondary : primary }

    init() {
        gallery = Gallery(pipeline)
        primary = PhotoView(pipeline)
        secondary = PhotoView(pipeline)
        super.init(frame:NSRect(x:0,y:0,width:1200,height:750))
        registerForDraggedTypes([.fileURL])
        addSubview(primary)
        addSubview(secondary)
        addSubview(gallery)
        setupSlider()
        gallery.film.choose = { [weak self] index, preview in
            self?.browser.select(index)
            if preview { self?.browser.show(.preview) }
        }
        browser.changed = { [weak self] kind in self?.update(kind) }
        for photo in [primary, secondary] { bind(photo) }
        update(.opened)
    }
    required init?(coder:NSCoder) { fatalError() }
    override func mouseDown(with event:NSEvent) {
        if header.contains(convert(event.locationInWindow,from:nil)) {
            if event.clickCount == 2 { window?.performZoom(nil) }
            else { window?.performDrag(with:event) }
        } else { super.mouseDown(with:event) }
    }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        dragging = !droppable(sender).isEmpty
        return dragging ? .copy : []
    }
    override func draggingExited(_ sender: NSDraggingInfo?) { dragging = false }
    override func draggingEnded(_ sender: NSDraggingInfo) { dragging = false }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        dragging = false
        let urls = droppable(sender)
        guard !urls.isEmpty else { return false }
        open(urls)
        return true
    }

    func open(_ urls: [URL]) { browser.open(urls) }

    func update(_ kind: Browser.Change) {
        let reset = kind == .opened
        if reset || state.mode != .preview { inspecting = false; leaveImmersion() }
        if reset || kind == .selected || state.mode != .preview { resetSample() }
        if reset { pipeline.clear() }
        let items = state.pair.map { state.files[$0] }
        presentPair(items,reset:reset)
        pipeline.warmUp(state.neighbors.filter { !items.contains($0) })
        gallery.reload(state)
        window?.title = state.current?.lastPathComponent ?? "Luma"
        refresh()
    }

    var header: CGRect { CGRect(x:0,y:0,width:bounds.width,height:56) }
    var bodyWidth: CGFloat { bounds.width - (inspecting ? inspectorWidth : 0) }
    var isGrid: Bool { state.mode == .grid }
    var stripHeight: CGFloat { state.files.count > 1 && !isGrid ? 102 : 0 }
    var footer: CGRect {
        let h: CGFloat = isGrid ? 56 : 48
        return CGRect(x:0,y:bounds.height-stripHeight-h,width:bodyWidth,height:h)
    }
    var stage: CGRect { immersive ? bounds : CGRect(x:18,y:header.maxY+6,width:bodyWidth-36,height:footer.minY-header.maxY-6) }

    override func arrange() {
        (window as? ViewerWindow)?.alignControls()
        placePhotos()
        if immersive {
            slider.isHidden = true
            gallery.place(.zero,columns:nil)
            if dragging { dropIndicator() }
            return
        }
        slider.isHidden = !isGrid
        gallery.place(isGrid ? CGRect(x:0,y:header.maxY,width:bodyWidth,height:footer.minY-header.maxY)
                             : CGRect(x:0,y:footer.maxY,width:bodyWidth,height:stripHeight),columns:isGrid ? columns : nil)
        toolbarButtons()
        if dragging { dropIndicator() }
        guard state.current != nil else {
            if !browser.scanning { welcomeButtons() }
            return
        }
        if browser.warning != nil { warningControl() }
        modeControls()
        if inspecting { inspectorControls() }
        if isGrid {
            slider.frame = CGRect(x:bodyWidth-253,y:footer.midY-14,width:193,height:28)
        } else if comparing { compareControls() }
        else { previewControls() }
    }

    override func draw(_ dirtyRect: NSRect) {
        if immersive { bounds.box(.black); return }
        bounds.box(Ink.canvas)
        drawHeader()
        if state.current == nil { drawWelcome() }
        if inspecting { drawInspector() }
        if state.current != nil {
            CGRect(x:0,y:footer.minY,width:bodyWidth,height:bounds.height-footer.minY).box(Ink.bar)
            if isGrid { drawGridFooter() }
            else {
                if !comparing { drawPreviewFooter() }
                divider()
            }
        }
    }
}
