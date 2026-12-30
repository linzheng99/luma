import CoreGraphics
import Foundation
import ImageIO

// Tiny synthetic gradients make the UI checks independent of a photo library.
let target = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
let space = CGColorSpace(name:CGColorSpace.sRGB)!
for i in 1...12 {
    let width = i.isMultiple(of:3) ? 880 : 1526
    let height = i == 4 ? 695 : 1040
    let context = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:0,
                            space:space,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
    let k = CGFloat(i)/12
    let colors: [CGFloat] = [0.05,k,0.78,1, 0.16,0.19,k*0.55,1]
    let gradient = CGGradient(colorSpace:space,colorComponents:colors,locations:nil,count:2)!
    context.drawLinearGradient(gradient,start:.zero,end:CGPoint(x:width,y:height),options:[])
    context.setFillColor(CGColor(red:1,green:0.87,blue:0.56,alpha:1))
    context.fillEllipse(in:CGRect(x:CGFloat(width-240)*k,y:CGFloat(height)*0.5,width:180,height:180))
    let url = target.appendingPathComponent(String(format:"Kamakura_%02d.jpg",i))
    let destination = CGImageDestinationCreateWithURL(url as CFURL,"public.jpeg" as CFString,1,nil)!
    CGImageDestinationAddImage(destination,context.makeImage()!,nil)
    guard CGImageDestinationFinalize(destination) else { exit(1) }
}
