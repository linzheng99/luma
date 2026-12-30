import AppKit
import CoreText
import LumaKit

extension NSColor {
    convenience init(_ value: Int, _ alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat(value >> 16 & 255)/255,
                  green: CGFloat(value >> 8 & 255)/255,
                  blue: CGFloat(value & 255)/255, alpha: alpha)
    }
}
enum Ink {
    static let canvas = NSColor(0x111215)
    static let bar = NSColor(0x1B1D20)
    static let inspector = NSColor(0x212327)
    static let well = NSColor(0x26282C)
    static let selected = NSColor(0x494D50)
    static let hair = NSColor.white.withAlphaComponent(0.105)
    static let title = NSColor(0xF7F8FA)
    static let text = NSColor(0xE5E6E8)
    static let secondary = NSColor(0xA4A6AE)
    static let faint = NSColor(0x757880)
    static let mint = NSColor(0x78EACB)
    static let dark = NSColor(0x112B26)
}

@MainActor enum Art {
    static func resource(_ file: String) -> URL {
        Bundle.main.resourceURL?.appendingPathComponent(file).existing ??
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources/" + file)
    }

    static func register() {
        for weight in ["Regular", "Medium", "SemiBold", "Bold"] {
            CTFontManagerRegisterFontsForURL(resource("Sora-\(weight).ttf") as CFURL, .process, nil)
        }
    }

    static let logo = NSImage(contentsOf: resource("Ermine.png"))
    static func drawLogo(_ rect: NSRect) {
        guard let logo else { return }
        NSGraphicsContext.saveGraphicsState()
        let path = NSBezierPath(roundedRect: rect, xRadius: rect.width * 0.225, yRadius: rect.height * 0.225)
        path.addClip()
        let s = logo.size
        logo.draw(in: rect, from: NSRect(origin: .zero, size:s).insetBy(dx: s.width*0.017, dy: s.height*0.017),
                  operation: .sourceOver, fraction: 1, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high])
        NSGraphicsContext.restoreGraphicsState()
    }
}

private extension URL {
    var existing: URL? { FileManager.default.fileExists(atPath: path) ? self : nil }
}

extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
    func centered(_ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: midX-w/2, y: midY-h/2, width: w, height: h)
    }
    func box(_ color: NSColor, _ radius: CGFloat = 0, stroke: NSColor? = nil, line: CGFloat = 1) {
        let path = NSBezierPath(roundedRect: self, xRadius: radius, yRadius: radius)
        color.setFill()
        path.fill()
        if let stroke {
            stroke.setStroke()
            path.lineWidth = line
            path.stroke()
        }
    }
    func border(_ color: NSColor, _ radius: CGFloat = 0, line: CGFloat = 1) {
        let path = NSBezierPath(roundedRect: self, xRadius: radius, yRadius: radius)
        color.setStroke()
        path.lineWidth = line
        path.stroke()
    }
}

func typeface(_ size: CGFloat, _ weight: NSFont.Weight = .regular, sora: Bool = false) -> NSFont {
    if sora {
        let style = weight >= .bold ? "Bold" : weight >= .semibold ? "SemiBold" : weight >= .medium ? "Medium" : "Regular"
        if let font = NSFont(name: "Sora-" + style, size: size) { return font }
    }
    return NSFont.systemFont(ofSize: size, weight: weight)
}

func textWidth(_ value: String, _ font: NSFont) -> CGFloat {
    ceil((value as NSString).size(withAttributes: [.font:font]).width)
}

func label(_ value: String, _ rect: NSRect, _ size: CGFloat = 14, _ color: NSColor = Ink.title,
           _ weight: NSFont.Weight = .regular, align: NSTextAlignment = .left, sora: Bool = false,
           truncate: NSLineBreakMode = .byTruncatingMiddle, mono: Bool = false) {
    guard !value.isEmpty, rect.width > 0 else { return }
    let font = mono ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight) : typeface(size, weight, sora: sora)
    let s = NSMutableParagraphStyle()
    s.alignment = align
    s.lineBreakMode = truncate
    let a: [NSAttributedString.Key: Any] = [.font:font, .foregroundColor:color, .paragraphStyle:s]
    let h = ceil((value as NSString).size(withAttributes: a).height)
    let line = NSRect(x:rect.minX, y:(rect.midY-h/2).rounded(), width:rect.width, height:h+1)
    (value as NSString).draw(with: line, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: a)
}

@MainActor private var glyphCache: [String:NSImage] = [:]

@MainActor func symbol(_ name: String, _ area: NSRect, _ size: CGFloat = 19, _ color: NSColor = Ink.text,
                      weight: NSFont.Weight = .regular) {
    let key = "\(name)-\(size)-\(color.description)-\(weight.rawValue)"
    var image = glyphCache[key]
    if image == nil, let source = NSImage(systemSymbolName:name, accessibilityDescription:nil) {
        let config = NSImage.SymbolConfiguration(pointSize: size, weight: weight)
            .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        image = source.withSymbolConfiguration(config)
        if glyphCache.count > 180 { glyphCache.removeAll() }
        glyphCache[key] = image
    }
    guard let image else { return }
    let w = image.size.width, h = image.size.height
    let r = NSRect(x:(area.midX - w/2).rounded(), y:(area.midY - h/2).rounded(), width:w,height:h)
    image.draw(in:r, from:.zero, operation:.sourceOver, fraction:1, respectFlipped:true, hints:nil)
}

func drawImage(_ image: CGImage, in rect: NSRect, fill: Bool = false, radius: CGFloat = 0, pixelated: Bool = false) {
    guard let ctx = NSGraphicsContext.current?.cgContext, !rect.isEmpty else { return }
    ctx.saveGState()
    defer { ctx.restoreGState() }
    var target = rect
    if fill || radius > 0 {
        ctx.addPath(CGPath(roundedRect:rect, cornerWidth:radius, cornerHeight:radius, transform:nil))
        ctx.clip()
    }
    if fill {
        let w = CGFloat(image.width), h = CGFloat(image.height), scale = max(rect.width/w, rect.height/h)
        target = rect.centered(w*scale,h*scale)
    }
    ctx.interpolationQuality = pixelated ? .none : .high
    ctx.translateBy(x: target.minX, y: target.maxY)
    ctx.scaleBy(x:1, y:-1)
    ctx.draw(image,in:CGRect(origin:.zero,size:target.size))
}

func byteSize(_ bytes: Int) -> String {
    if bytes < 1000 { return "\(bytes) B" }
    if bytes < 1_000_000 { return String(format:"%.0f KB", Double(bytes)/1000) }
    return String(format:"%.1f MB", Double(bytes)/1_000_000)
}

class Surface: NSView {
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
