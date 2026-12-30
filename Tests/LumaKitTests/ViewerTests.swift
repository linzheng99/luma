import XCTest
import ImageIO
import UniformTypeIdentifiers
import LumaKit

final class ViewerTests: XCTestCase {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("Luma \(UUID()) 旅行", isDirectory: true)
    func file(_ name: String) -> URL { root.appendingPathComponent(name) }
    override func setUpWithError() throws { try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false) }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: root) }

    func testFolderIsShallowAndNaturallySorted() throws {
        for name in ["10.jpg", "2.PNG", "01.heic", "5.weBP", ".hidden.gif", "a.pdf", "note.txt"] {
            try Data([1]).write(to: file(name))
        }
        try FileManager.default.createDirectory(at: file("sub.jpg"), withIntermediateDirectories: false)
        try Data([1]).write(to: file("sub.jpg/4.png"))
        XCTAssertEqual(try Folder.scan(root).map(\.lastPathComponent), ["01.heic", "2.PNG", "5.weBP", "10.jpg"])
    }
}

extension ViewerTests {
    func testSelectionKeepsTheFileWhileExpanding() throws {
        let urls = (1...8).map { file("\($0).webp") }
        var s = Selection()
        s.open([urls[3]])
        XCTAssertEqual(s.current, urls[3])
        s.expand(urls)
        XCTAssertEqual(s.index, 3)
        XCTAssertEqual(s.neighbors, [urls[2], urls[4], urls[1], urls[5]])
        s.step(-1)
        XCTAssertEqual(s.current, urls[2])
        s.step(-20)
        XCTAssertEqual(s.current, urls[0])
        s.step(30)
        XCTAssertEqual(s.current, urls[7])
    }
}

extension ViewerTests {
    func testPairNeverDuplicatesAndFollowsTheActiveImage() throws {
        let urls = (1...5).map { file("file\($0).jpg") }
        var s = Selection()
        s.open(urls)
        s.select(3)
        s.show(.compare)
        XCTAssertEqual(s.pair, [3, 4])
        s.select(4)
        XCTAssertEqual(s.side, 1)
        s.step(-1)
        XCTAssertEqual(s.pair, [3, 2])
        s.swap()
        XCTAssertEqual(s.pair, [2, 3])
        XCTAssertEqual(s.current, urls[2])
        s.expand(Array(urls.dropFirst()))
        XCTAssertEqual(s.pair, [1, 2])
        s.show(.grid)
        XCTAssertEqual(s.index, 1)
        s.open([urls[0]])
        s.show(.compare)
        XCTAssertEqual(s.mode, .preview)
    }
}

extension ViewerTests {
    func makeImage(_ url: URL, orientation: Int = 1) throws {
        let bytes: [UInt8] = [255,0,0,255, 0,255,0,255, 0,0,255,255, 0,0,0,0, 255,0,255,255, 113,229,204,255]
        let data = try XCTUnwrap(CGDataProvider(data: Data(bytes) as CFData))
        let image = try XCTUnwrap(CGImage(width: 2, height: 3, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 8,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: data, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
        let kind = url.pathExtension == "png" ? UTType.png : .tiff
        let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, kind.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, image, [kCGImagePropertyOrientation:orientation] as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
    }
}

extension ViewerTests {
    func testDecodeIsOrientedBoundedAndRejectsBrokenFiles() throws {
        let url = file("exif.tif")
        try makeImage(url, orientation: 6)
        let frame = try ImageDecoder.read(url, limit: 2)
        XCTAssertEqual(frame.info.size, CGSize(width: 3, height: 2))
        XCTAssertEqual(frame.info.format, "TIFF")
        XCTAssertGreaterThan(frame.info.bytes, 0)
        XCTAssertTrue(frame.info.alpha)
        XCTAssertEqual(frame.image.width, 2)
        XCTAssertLessThanOrEqual(frame.image.height, 2)
        try Data("broken".utf8).write(to: file("bad.png"))
        XCTAssertThrowsError(try ImageDecoder.read(file("bad.png"), limit: 160))
    }
}

extension ViewerTests {
    func testSamplerReadsTopLeftForAllExifOrientationsAndAlpha() throws {
        let first = ["#FF0000","#00FF00","#71E5CC","#FF00FF","#FF0000","#FF00FF","#71E5CC","#00FF00"]
        for o in 1...8 {
            let url = file("p\(o).tif")
            try makeImage(url, orientation: o)
            XCTAssertEqual(try ImageDecoder.sample(url, at: .zero).hex, first[o-1], "orientation \(o)")
        }
        let normal = file("normal.png")
        try makeImage(normal)
        XCTAssertEqual(try ImageDecoder.sample(normal, at: CGPoint(x: 0.9, y: 0.5)).alpha, 0)
        XCTAssertEqual(try ImageDecoder.sample(normal, at: CGPoint(x: 0.9, y: 0.99)).hex, "#71E5CC")
        XCTAssertThrowsError(try ImageDecoder.sample(normal, at: CGPoint(x: -0.1, y: 0.5)))
    }
}

extension ViewerTests {
    func testCanvasKeepsZoomAnchorAndMapsRotatedPixels() throws {
        var camera = Camera()
        let view = CGRect(x: 0, y: 0, width: 800, height: 600)
        let size = CGSize(width: 3200, height: 1600)
        let anchor = CGPoint(x: 300, y: 240)
        let original = camera.layout(in: view, image: size)
        XCTAssertEqual(original.frame, CGRect(x: 0, y: 100, width: 800, height: 400))
        XCTAssertEqual(original.scale * 2, 0.5)
        XCTAssertNil(original.point(at: .zero))
        camera.zoom(to: 2, about: anchor, in: view, image: size)
        let zoomed = camera.layout(in: view, image: size)
        XCTAssertEqual(try XCTUnwrap(zoomed.point(at: anchor)).x, 0.375, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(zoomed.point(at: anchor)).y, 0.35, accuracy: 0.0001)
        camera.move(CGPoint(x: 4000, y: 0), in: view, image: size)
        XCTAssertEqual(camera.layout(in: view, image: size).frame.minX, 0, accuracy: 0.0001)
        camera.rotate()
        let rotated = camera.layout(in: view, image: size)
        XCTAssertEqual(rotated.frame, CGRect(x: 250, y: 0, width: 300, height: 600))
        let p = try XCTUnwrap(rotated.point(at: CGPoint(x: 325, y: 60)))
        XCTAssertEqual(p.x, 0.1, accuracy: 0.001)
        XCTAssertEqual(p.y, 0.75, accuracy: 0.001)
    }
}

extension ViewerTests {
    func testOnlyVisibleThumbnailsAreRequestedInLargeFolders() throws {
        let grid = Tiles(viewport: CGSize(width: 1200, height: 638), count: 5000, columns: 4)
        let last = grid.rect(4999)
        XCTAssertEqual(grid.index(at: CGPoint(x: last.midX, y: last.midY)), 4999)
        XCTAssertNil(grid.index(at: CGPoint(x: last.minX - 3, y: last.midY)))
        XCTAssertLessThanOrEqual(grid.visible(CGRect(x: 0, y: last.minY-430, width: 1200, height: 638)).count, 20)
        let strip = Tiles(viewport: CGSize(width: 1200, height: 96), count: 5000, columns: nil)
        let visible = strip.visible(CGRect(x: 144000, y: 0, width: 1200, height: 96))
        XCTAssertLessThan(visible.count, 17)
        XCTAssertGreaterThan(visible.first ?? 0, 1000)
        XCTAssertEqual(strip.index(at: CGPoint(x: strip.rect(234).midX, y: 44)), 234)
    }
}

extension ViewerTests {
    func testCacheTrimsByCostAndRetainsRecentViews() throws {
        let cache = BoundedCache<String,Int>(bytes: 100, count: 3)
        cache.insert(1, for: "a", cost: 40)
        cache.insert(2, for: "b", cost: 50)
        XCTAssertEqual(cache["a"], 1)
        cache.insert(3, for: "c", cost: 40)
        XCTAssertNil(cache["b"])
        cache.insert(4, for: "c", cost: 15)
        XCTAssertEqual(cache.cost, 55)
        cache.insert(5, for: "d", cost: 110)
        XCTAssertNil(cache["d"])
        XCTAssertEqual(cache["c"], 4)
        cache.removeAll()
        XCTAssertEqual(cache.cost, 0)
    }
}

extension ViewerTests {
    func testFiveThousandEntriesKeepNaturalPosition() throws {
        let fm = FileManager.default
        let prototype = file(".base.png")
        try makeImage(prototype)
        for i in (1...5000).reversed() {
            try fm.linkItem(at: prototype, to: file("图片 \(i).png"))
        }
        let first = file("图片 3421.png")
        var s = Selection()
        s.open([first])
        let start = Date()
        s.expand(try Folder.scan(root))
        print("5k listing: \(Int(-start.timeIntervalSinceNow * 1000)) ms")
        XCTAssertEqual(s.files.count, 5000)
        XCTAssertEqual(s.index, 3420)
        XCTAssertEqual(s.neighbors.count, 4)
        XCTAssertEqual(s.current, first)
    }
}
