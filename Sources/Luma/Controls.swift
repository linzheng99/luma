import AppKit

final class CommandButton: NSButton {
    var render: (NSRect) -> Void = { _ in }
    var onClick: () -> Void = {}
    var hover = true
    private var inside = false
    private var area: NSTrackingArea?
    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    init() {
        super.init(frame:.zero)
        title = ""
        isBordered = false
        focusRingType = .none
        target = self
        action = #selector(fire)
        setButtonType(.momentaryChange)
    }
    required init?(coder:NSCoder) { fatalError() }
    @objc private func fire() { if isEnabled { onClick() } }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area { removeTrackingArea(area) }
        let tracker = NSTrackingArea(rect:.zero, options:[.mouseEnteredAndExited,.activeInActiveApp,.inVisibleRect],
                                     owner:self, userInfo:nil)
        addTrackingArea(tracker)
        area = tracker
        inside = window.map { bounds.contains(convert($0.mouseLocationOutsideOfEventStream, from:nil)) } ?? false
        needsDisplay = true
    }
    override func mouseEntered(with event:NSEvent) { inside = true; needsDisplay = true }
    override func mouseExited(with event:NSEvent) { inside = false; needsDisplay = true }
    override func draw(_ dirtyRect:NSRect) {
        if isEnabled && hover && (inside || isHighlighted) {
            bounds.insetBy(dx:1,dy:1).box(.white.withAlphaComponent(isHighlighted ? 0.14 : 0.075), 7)
        }
        let context = NSGraphicsContext.current?.cgContext
        context?.saveGState()
        if !isEnabled { context?.setAlpha(0.32) }
        else if isHighlighted { context?.setAlpha(0.7) }
        render(bounds)
        context?.restoreGState()
        if window?.firstResponder === self { bounds.insetBy(dx:1,dy:1).border(Ink.mint,7) }
    }
}

class Panel: Surface {
    private(set) var buttons:[String:CommandButton] = [:]
    private var used = Set<String>()
    func arrange() {}
    override func layout() {
        super.layout()
        used.removeAll(keepingCapacity:true)
        arrange()
        for (key,item) in buttons where !used.contains(key) && !item.isHidden { item.isHidden = true }
    }

    func refresh() {
        needsLayout = true
        needsDisplay = true
    }

    @discardableResult func button(_ key: String, _ rect: CGRect, _ tip: String,
                                   enabled: Bool = true, hover: Bool = true,
                                   action: @escaping () -> Void,
                                   draw: @escaping (CGRect) -> Void) -> CommandButton {
        let b = buttons[key] ?? CommandButton()
        if buttons[key] == nil {
            buttons[key] = b
            b.identifier = NSUserInterfaceItemIdentifier(key)
            addSubview(b)
        }
        used.insert(key)
        if b.isHidden { b.isHidden = false }
        if b.frame != rect { b.frame = rect }
        b.isEnabled = enabled
        if b.toolTip != tip { b.toolTip = tip; b.setAccessibilityLabel(tip) }
        b.onClick = action
        b.hover = hover
        b.render = draw
        b.needsDisplay = true
        return b
    }

    func icon(_ key:String, _ rect: CGRect, _ name:String, _ tip:String,
              color:NSColor = Ink.text, size:CGFloat = 18, enabled:Bool = true, action:@escaping ()->Void) {
        button(key,rect,tip,enabled:enabled,action:action) { symbol(name,$0,size,color) }
    }
}
