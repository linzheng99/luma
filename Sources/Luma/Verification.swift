#if LUMA_VERIFY
import AppKit
import LumaKit

@MainActor enum Verification {
    static func require(_ test: @autoclosure () -> Bool, _ label: String) {
        guard test() else {
            FileHandle.standardError.write(Data("FAIL \(label)\n".utf8))
            exit(1)
        }
        print("PASS \(label)")
    }

    static func wait(_ label: String, until ready: () -> Bool) async {
        let deadline = Date().addingTimeInterval(15)
        while !ready() && Date() < deadline { try? await Task.sleep(nanoseconds: 20_000_000) }
        require(ready(), label)
    }

    static func click(_ key: String, in panel: Panel) {
        panel.window?.contentView?.layoutSubtreeIfNeeded()
        guard let b = panel.buttons[key], b.isEnabled, !b.isHiddenOrHasHiddenAncestor else {
            require(false, "Button \(key) should be available")
            return
        }
        b.performClick(nil)
        panel.window?.contentView?.layoutSubtreeIfNeeded()
    }

    static func capture(_ name: String, _ window: ViewerWindow, _ root: URL) async {
        let viewer = window.studio
        for _ in 0..<150 {
            window.contentView?.superview?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            try? await Task.sleep(nanoseconds:20_000_000)
            if viewer.pipeline.pendingCount == 0 && viewer.pipeline.warmingCount == 0 && !viewer.browser.scanning { break }
        }
        try? await Task.sleep(nanoseconds:100_000_000)
        window.displayIfNeeded()
        let view = viewer.superview ?? viewer
        guard let rep = NSBitmapImageRep(bitmapDataPlanes:nil,
            pixelsWide:Int(view.bounds.width*2),pixelsHigh:Int(view.bounds.height*2),
            bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,
            colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0) else { exit(3) }
        rep.size = view.bounds.size
        view.cacheDisplay(in:view.bounds,to:rep)
        let output = root.appendingPathComponent("Preview/\(name).png")
        guard let data = rep.representation(using:.png,properties:[:]) else { exit(3) }
        do { try data.write(to:output,options:.atomic) } catch { exit(3) }
        print("VIEW \(name) \(rep.pixelsWide) × \(rep.pixelsHigh)")
    }

    static func run(_ window: ViewerWindow, root: URL) async {
        let viewer = window.studio
        let photos = root.appendingPathComponent("Kamakura", isDirectory: true)
        let fourth = photos.appendingPathComponent("Kamakura_04.jpg")
        viewer.open([fourth])
        require(viewer.browser.state.current == fourth, "Open the clicked photo before listing")
        await wait("Expand to 12 siblings and decode the preview") {
            viewer.browser.state.files.count == 12 && viewer.primary.photo != nil
        }
        require(viewer.browser.state.index == 3, "Preserve position four")
        click("next", in:viewer)
        require(viewer.browser.state.index == 4, "Next advances to fifth")
        click("previous", in:viewer)
        await wait("Previous returns to the correct image") { viewer.primary.url == fourth && viewer.primary.photo != nil }
        click("original", in:viewer)
        require(abs(viewer.primary.percent - 100) < 0.1, "One source pixel per display pixel")
        click("rotate", in:viewer)
        require(viewer.primary.camera.turns == 1, "Rotate only the view")
        for _ in 0..<3 { click("rotate", in:viewer) }
        click("plus", in:viewer)
        require(viewer.primary.camera.factor > 1, "Zoom in")
        click("fit", in:viewer)
        require(viewer.primary.camera.factor == 1 && viewer.primary.camera.turns == 0, "Return to fit")
        await capture("01-Preview",window,root)
        click("grid",in:viewer)
        require(viewer.browser.state.mode == .grid && viewer.primary.isHidden, "Grid uses the same selection")
        await capture("02-Grid",window,root)
        viewer.slider.doubleValue = 0
        viewer.sizeChanged()
        viewer.layoutSubtreeIfNeeded()
        require(viewer.gallery.film.tiles.columns == 8,"The grid slider changes density")
        viewer.slider.doubleValue = 4
        viewer.sizeChanged()
        viewer.layoutSubtreeIfNeeded()
        let film = viewer.gallery.film
        film.pick(at:film.tiles.rect(10).center,clicks:1)
        require(viewer.state.index == 10 && viewer.isGrid,"Single click selects a thumbnail")
        film.pick(at:film.tiles.rect(3).center,clicks:2)
        require(viewer.state.index == 3 && !viewer.isGrid,"Double click opens in preview")
        click("grid",in:viewer)
        click("preview",in:viewer)
        require(viewer.browser.state.current == fourth && !viewer.primary.isHidden, "Preview restores the selected image")
        click("compare",in:viewer)
        await wait("Show two distinct images in compare mode") {
            viewer.primary.photo != nil && viewer.secondary.photo != nil && !viewer.secondary.isHidden
        }
        require(viewer.state.pair == [3,4] && viewer.primary.url != viewer.secondary.url,"Compare uses fourth and fifth")
        click("plus",in:viewer)
        require(viewer.primary.camera.factor > 1 && viewer.primary.camera.factor == viewer.secondary.camera.factor,"Linked zoom follows the active side")
        click("link",in:viewer)
        click("plus",in:viewer)
        require(viewer.primary.camera.factor != viewer.secondary.camera.factor,"Independent zoom preserves the other side")
        click("link",in:viewer)
        click("fit",in:viewer)
        click("swap",in:viewer)
        require(viewer.state.pair == [4,3] && viewer.active.url == fourth,"Swap keeps the active image")
        click("swap",in:viewer)
        viewer.secondary.click(at:viewer.secondary.bounds.center,count:1)
        require(viewer.state.side == 1,"Click selects B")
        film.pick(at:film.tiles.rect(9).center,clicks:1)
        require(viewer.state.pair == [3,9],"A thumbnail replaces only B")
        film.pick(at:film.tiles.rect(4).center,clicks:1)
        viewer.primary.click(at:viewer.primary.bounds.center,count:1)
        await wait("Comparison is ready") { viewer.primary.photo != nil && viewer.secondary.photo != nil }
        await capture("03-Compare",window,root)
        click("preview",in:viewer)
        let ermine = root.appendingPathComponent("Transparent/Ermine.png")
        viewer.open([ermine])
        await wait("Transparent single file opens without a filmstrip") {
            viewer.primary.info?.alpha == true && viewer.gallery.isHidden && !viewer.browser.scanning
        }
        click("info",in:viewer)
        click("bg1",in:viewer)
        require(viewer.primary.backdrop.title == "白色","White backdrop")
        click("bg0",in:viewer)
        require(viewer.primary.backdrop.title == "棋盘格","Checker backdrop")
        click("picker",in:viewer)
        viewer.primary.click(at:viewer.primary.bounds.center,count:1)
        await wait("Eyedropper updates the copy button") { viewer.buttons["copy"]?.isEnabled == true }
        await capture("04-Inspector",window,root)
        var saved = ""
        viewer.clipboard = { saved = $0 }
        click("copy",in:viewer)
        require(saved.hasPrefix("#") && saved.count == 7 && saved == viewer.sampled?.hex,"Copy sampled HEX without changing system clipboard")
        click("closeInfo",in:viewer)
        require(!viewer.primary.picking && !viewer.inspecting && viewer.sampled == nil,"Closing inspector exits color sampling")
        let container = viewer.superview!
        window.displayIfNeeded()
        func receivesClicks(_ key: String) -> Bool {
            guard let button = viewer.buttons[key] else { return false }
            let point = button.convert(button.bounds.center,to:container.superview)
            guard let actual = container.hitTest(point) else { return false }
            return actual === button || actual.isDescendant(of:button)
        }
        require(receivesClicks("info") && receivesClicks("grid"),"Title bar does not intercept toolbar clicks")
        click("favorite",in:viewer)
        require(viewer.buttons["favorite"]?.toolTip?.contains("取消收藏") == true,"Add favorite")
        click("favorite",in:viewer)
        require(viewer.buttons["favorite"]?.toolTip?.contains("取消收藏") == false,"Remove favorite")
        require(receivesClicks("more") && receivesClicks("share"),"Share and more buttons are accessible")
        viewer.browser.clear()
        viewer.layoutSubtreeIfNeeded()
        require(receivesClicks("open"), "Open files or folders from welcome screen")
        await capture("05-Welcome",window,root)
        viewer.open([root.appendingPathComponent("Empty",isDirectory:true)])
        await wait("Empty directory has a recovery action") { !viewer.browser.scanning && viewer.browser.warning != nil && viewer.buttons["open"]?.isHidden == false }
        viewer.open([root.appendingPathComponent("Broken/Unreadable.png")])
        await wait("Corrupt image shows recoverable error") { viewer.primary.failed && !viewer.browser.scanning }
        await capture("06-Error",window,root)
        viewer.open([photos])
        viewer.open([ermine])
        viewer.open([fourth])
        await wait("Overlapping opens keep the latest folder") {
            viewer.state.index == 3 && viewer.state.files.count == 12 && viewer.primary.info != nil && !viewer.browser.scanning
        }
        func key(_ code:UInt16,_ char:String="",_ flags:NSEvent.ModifierFlags = []) {
            guard let event = NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:flags,
                timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:window.windowNumber,context:nil,
                characters:char,charactersIgnoringModifiers:char,isARepeat:false,keyCode:code) else { exit(3) }
            if flags.contains(.command) { _ = NSApp.mainMenu?.performKeyEquivalent(with:event) }
            else { window.sendEvent(event) }
            viewer.layoutSubtreeIfNeeded()
        }
        key(124,"\u{F703}",[.function,.numericPad])
        require(viewer.state.index == 4,"Right arrow")
        key(123,"\u{F702}",[.function,.numericPad])
        require(viewer.state.index == 3,"Left arrow")
        key(19,"2",.command)
        require(viewer.isGrid,"Command-2 switches to grid")
        key(125,"\u{F701}")
        require(viewer.state.index == 7,"Down arrow moves one grid row")
        key(126,"\u{F700}")
        key(36,"\r")
        require(viewer.state.current == fourth && !viewer.isGrid,"Return opens the selected thumbnail")
        key(49," ")
        require(viewer.gallery.isHidden && viewer.primary.frame == viewer.bounds && viewer.primary.immersive,"Space fills the window")
        await capture("07-Immersive",window,root)
        key(53,"\u{1b}")
        require(!viewer.gallery.isHidden && !viewer.primary.immersive,"Escape restores the interface")
        key(34,"i",.command)
        require(viewer.inspecting,"Command-I shows image information")
        click("picker",in:viewer)
        key(53,"\u{1b}")
        require(viewer.inspecting && !viewer.primary.picking,"Escape first stops picking")
        key(53,"\u{1b}")
        require(!viewer.inspecting,"Escape hides the inspector")
        key(20,"3",.command)
        require(viewer.comparing,"Command-3 toggles compare")
        let originalPair = viewer.state.pair
        key(7,"x")
        require(viewer.state.pair == originalPair.reversed() && viewer.state.side == 1,"X swaps A and B")
        key(48,"\t")
        require(viewer.state.side == 0,"Tab activates the opposite image")
        key(53,"\u{1b}")
        require(viewer.state.mode == .preview,"Escape returns to preview")
        let close = window.standardWindowButton(.closeButton)!
        let position = viewer.convert(close.bounds.center,from:close)
        require(abs(position.y-viewer.header.midY) < 2 && !close.isHiddenOrHasHiddenAncestor,"Window controls vertically align with the toolbar")
        require(receivesClicks("info") && receivesClicks("grid") && receivesClicks("more"),"Toolbar hit testing after relayout")
        let closeHit = container.hitTest(close.convert(close.bounds.center,to:container.superview))
        require(closeHit === close || closeHit?.isDescendant(of:close) == true,"System close button is clickable")
        require(viewer.permitted([photos]) && viewer.permitted([fourth,ermine]) &&
                !viewer.permitted([photos,ermine]) && !viewer.permitted([root.appendingPathComponent("ignored.txt")]),
                "Drag accepts a directory or a list of images")
        viewer.open([fourth,ermine,fourth])
        require(viewer.state.files == [fourth,ermine] && !viewer.browser.scanning, "Multi-open keeps just the selected files")
        key(124,"\u{F703}",[.function,.numericPad])
        key(15,"r",.command)
        await wait("Refresh a multi-selection without expanding folders") {
            viewer.state.current == ermine && viewer.primary.info != nil && viewer.state.files.count == 2
        }
        viewer.open([photos])
        await wait("A folder starts on the first image") {
            viewer.state.index == 0 && viewer.state.files.count == 12 && viewer.primary.info != nil
        }
        key(34,"i",.command)
        window.setContentSize(NSSize(width:900,height:600))
        await capture("08-Compact",window,root)
        func footerSeparated() -> Bool {
            guard let next = viewer.buttons["next"], let rotate = viewer.buttons["rotate"] else { return false }
            return next.frame.maxX + 6 <= rotate.frame.minX
        }
        require(footerSeparated(),"Navigation and rotation have separate hit regions at minimum size")
        key(53,"\u{1b}")
        let large = root.appendingPathComponent("Large",isDirectory:true)
        do {
            try FileManager.default.createDirectory(at:large,withIntermediateDirectories:false)
            for i in 1...512 {
                try FileManager.default.linkItem(at:fourth,to:large.appendingPathComponent("Photo \(i).jpg"))
            }
        } catch { require(false,"Could not create temporary folder") }
        viewer.open([large.appendingPathComponent("Photo 320.jpg")])
        await wait("Find the 320th of 512 files") {
            !viewer.browser.scanning && viewer.state.index == 319 && viewer.state.files.count == 512 && viewer.primary.info != nil
        }
        key(19,"2",.command)
        key(119,"\u{F72B}")
        await capture("09-End",window,root)
        require(viewer.isGrid && viewer.state.index == 511 && film.visibleRect.intersects(film.tiles.rect(511)),
                "End scrolls the grid to the last row")
        key(115,"\u{F729}")
        require(viewer.state.index == 0 && film.visibleRect.intersects(film.tiles.rect(0)), "Home reveals the first row")
        key(36,"\r")
        for _ in 0..<24 { key(124,"\u{F703}",[.function,.numericPad]) }
        key(119,"\u{F72B}")
        await wait("Rapid navigation finishes on the correct photo") {
            viewer.primary.url?.lastPathComponent == "Photo 512.jpg" && viewer.primary.info != nil &&
            viewer.pipeline.pendingCount == 0 && viewer.pipeline.warmingCount == 0
        }
        require(film.visibleRect.intersects(film.tiles.rect(511)), "The filmstrip follows rapid navigation")
        key(34,"i",.command)
        require(footerSeparated(),"Three-digit navigation fits in the compact window")
        print("METRIC thumbnail and proxy cache \(viewer.pipeline.cachedBytes) bytes")
        require(viewer.pipeline.cachedBytes <= 100 << 20,"Thumbnail and proxy caches stay within budget")
        print("UI checks passed")
        exit(0)
    }
}
#endif
