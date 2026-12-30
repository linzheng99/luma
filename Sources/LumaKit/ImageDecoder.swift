import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

public struct ImageInfo {
    public let size: CGSize
    public let bytes: Int
    public let format: String
    public let profile: String
    public let alpha: Bool
    public let orientation: Int
    public let frames: Int
    public var longest: Int { Int(max(size.width, size.height)) }
    public var dimensions: String { "\(Int(size.width)) × \(Int(size.height))" }
}

public final class Frame {
    public let info: ImageInfo
    public let image: CGImage
    public var cost: Int { image.bytesPerRow * image.height }
    public var resolution: Int { max(image.width, image.height) }

    init(info: ImageInfo, image: CGImage) {
        self.info = info
        self.image = image
    }
}

public enum ImageDecoder {
    public enum DecodeError: Error { case unavailable, corrupt, tooLarge, invalidPoint }

    static func source(_ url: URL) throws -> CGImageSource {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, options) else {
            throw DecodeError.unavailable
        }
        return source
    }

    static func properties(_ src: CGImageSource) throws -> [CFString: Any] {
        guard let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int,
              let height = props[kCGImagePropertyPixelHeight] as? Int, width > 0, height > 0
        else { throw DecodeError.corrupt }
        guard width <= 1_000_000, height <= 1_000_000, width * height <= 500_000_000 else { throw DecodeError.tooLarge }
        return props
    }

    public static func read(_ url: URL, limit: Int) throws -> Frame {
        let src = try source(url)
        let p = try properties(src)
        let width = p[kCGImagePropertyPixelWidth] as! Int
        let height = p[kCGImagePropertyPixelHeight] as! Int
        let orient = p[kCGImagePropertyOrientation] as? Int ?? 1
        let size = orient >= 5 ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
        let longest = max(width, height)
        // Allow 1:1 viewing for typical photographs without unbounded thumbnail allocations.
        let cap = Int(sqrt(25_000_000 * Double(longest) / Double(min(width, height))))
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: max(1, min(limit, longest, cap, 12_288)),
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) else {
            throw DecodeError.corrupt
        }
        let name = CGImageSourceGetType(src).flatMap { UTType($0 as String)?.preferredFilenameExtension }
        let ext = (name ?? url.pathExtension).uppercased()
        let opaque: [CGImageAlphaInfo] = [.none, .noneSkipFirst, .noneSkipLast]
        let profile = p[kCGImagePropertyProfileName] as? String ?? p[kCGImagePropertyColorModel] as? String ?? "未知"
        let info = ImageInfo(size: size, bytes: (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0,
            format: ext == "TIF" ? "TIFF" : (ext == "JPG" ? "JPEG" : ext),
            profile: profile.contains("sRGB") ? "sRGB" : profile,
            alpha: p[kCGImagePropertyHasAlpha] as? Bool ?? !opaque.contains(image.alphaInfo),
            orientation: orient, frames: CGImageSourceGetCount(src))
        return Frame(info: info, image: image)
    }
}
