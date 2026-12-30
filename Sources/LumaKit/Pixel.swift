import Foundation
import CoreGraphics
import ImageIO

public struct Pixel: Equatable {
    public let red, green, blue, alpha: Int
    public var hex: String { String(format: "#%02X%02X%02X", red, green, blue) }
}

extension ImageDecoder {
    /// Image-space coordinates start at the top left, after EXIF but before viewer rotation.
    public static func sample(_ url: URL, at point: CGPoint) throws -> Pixel {
        guard (0..<1).contains(point.x), (0..<1).contains(point.y) else { throw DecodeError.invalidPoint }
        let src = try source(url)
        let metadata = try properties(src)
        let o = metadata[kCGImagePropertyOrientation] as? Int ?? 1
        guard let image = CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCache: false] as CFDictionary)
        else { throw DecodeError.corrupt }

        let x = Int((o >= 5 ? point.y : point.x) * CGFloat(image.width))
        let y = Int((o >= 5 ? point.x : point.y) * CGFloat(image.height))
        let col = [2,3,7,8].contains(o) ? image.width - 1 - x : x
        let row = [3,4,6,7].contains(o) ? image.height - 1 - y : y
        guard let crop = image.cropping(to: CGRect(x: col, y: row, width: 1, height: 1)),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { throw DecodeError.corrupt }
        var rgba = [UInt8](repeating: 0, count: 4)
        try rgba.withUnsafeMutableBytes { buffer in
            guard let ctx = CGContext(data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8,
                    bytesPerRow: 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { throw DecodeError.corrupt }
            ctx.setBlendMode(.copy)
            ctx.draw(crop, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        let a = Int(rgba[3])
        func channel(_ byte: UInt8) -> Int { a == 0 ? 0 : min(255, (Int(byte) * 255 + a / 2) / a) }
        return Pixel(red: channel(rgba[0]), green: channel(rgba[1]), blue: channel(rgba[2]), alpha: a)
    }
}
