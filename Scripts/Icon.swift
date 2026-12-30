import AppKit

let source = URL(fileURLWithPath:CommandLine.arguments[1])
let destination = URL(fileURLWithPath:CommandLine.arguments[2],isDirectory:true)
guard let logo = NSImage(contentsOf:source) else { fatalError("Missing ermine artwork") }
try FileManager.default.createDirectory(at:destination,withIntermediateDirectories:true)
for base in [16,32,128,256,512] {
    for scale in [1,2] {
        try autoreleasepool {
            let pixels = base*scale, n = CGFloat(pixels)
            let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:pixels,pixelsHigh:pixels,
                                          bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,
                                          colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:32)!
            NSGraphicsContext.saveGraphicsState()
            defer { NSGraphicsContext.restoreGraphicsState() }
            let context = NSGraphicsContext(bitmapImageRep:bitmap)!
            NSGraphicsContext.current = context
            context.imageInterpolation = .high
            context.cgContext.clear(CGRect(x:0,y:0,width:n,height:n))
            let margin = (n * 0.097).rounded()
            let area = NSRect(x:margin,y:margin,width:n-2*margin,height:n-2*margin)
            let radius = area.width*0.225
            let path = NSBezierPath(roundedRect:area,xRadius:radius,yRadius:radius)
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowOffset = .init(width:0,height:-n*0.017)
            shadow.shadowBlurRadius = n*0.025
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.34)
            shadow.set()
            NSColor.black.setFill()
            path.fill()
            NSGraphicsContext.restoreGraphicsState()
            path.addClip()
            let crop = logo.size.width * 0.017
            let sourceArea = NSRect(origin:.zero,size:logo.size).insetBy(dx:crop,dy:crop)
            logo.draw(in:area,from:sourceArea,operation:.sourceOver,fraction:1)
            if pixels >= 64 {
                NSColor.white.withAlphaComponent(0.24).setStroke()
                path.lineWidth = 0.005*n
                path.stroke()
            }
            context.flushGraphics()
            let name = "icon_\(base)x\(base)" + (scale == 2 ? "@2x.png" : ".png")
            try bitmap.representation(using:.png,properties:[:])!.write(to:destination.appendingPathComponent(name))
        }
    }
}

