import AppKit
import LumaKit

final class ViewerWindow: NSWindow, NSWindowDelegate {
    let studio = Studio()

    init() {
        super.init(contentRect:studio.bounds,styleMask:[.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],
                   backing:.buffered,defer:false)
        title = "Luma"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false
        backgroundColor = Ink.canvas
        isRestorable = false
        collectionBehavior.insert(.fullScreenPrimary)
        appearance = NSAppearance(named:.darkAqua)
        contentMinSize = NSSize(width:900,height:600)
        contentView = studio
        delegate = self
        center()
    }
    override func sendEvent(_ event:NSEvent) {
        if event.type == .keyDown, studio.handleKey(event) { return }
        super.sendEvent(event)
    }

    func alignControls() {
        guard !styleMask.contains(.fullScreen) else { return }
        for kind in [NSWindow.ButtonType.closeButton,.miniaturizeButton,.zoomButton] {
            if let button = standardWindowButton(kind),button.isHidden != studio.immersive {
                button.isHidden = studio.immersive
            }
        }
        guard !studio.immersive, let close = standardWindowButton(.closeButton),
              let root = studio.superview else { return }
        var group: NSView = close
        while let parent = group.superview, parent !== root { group = parent }
        guard group !== root, group !== studio, group.superview === root, group.frame.height < 100 else { return }
        let y = studio.convert(close.bounds.center,from:close).y
        let dy = studio.header.midY-y
        guard abs(dy) > 0.25 else { return }
        let origin = group.frame.origin
        group.setFrameOrigin(NSPoint(x:origin.x,y:origin.y+(root.isFlipped ? dy : -dy)))
    }
    func windowDidResize(_ notification:Notification) { alignControls() }
    func windowDidBecomeKey(_ notification:Notification) { alignControls() }
    func windowDidExitFullScreen(_ notification:Notification) { studio.refresh() }
    func windowWillClose(_ notification: Notification) {
        studio.browser.clear()
    }
    func reveal() {
        if isMiniaturized { deminiaturize(nil) }
        makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }
}
