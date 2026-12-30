import AppKit
import LumaKit
import UniformTypeIdentifiers

@MainActor final class Favorites {
    private let key = "PinnedFiles"
    #if LUMA_VERIFY
    private var paths: [String] = []
    #else
    private var paths = UserDefaults.standard.stringArray(forKey:"PinnedFiles") ?? []
    #endif
    var files: [URL] { paths.map { URL(fileURLWithPath:$0,isDirectory:false) } }
    func contains(_ file:URL) -> Bool { paths.contains(file.path) }
    func toggle(_ file:URL) {
        if let i = paths.firstIndex(of:file.path) { paths.remove(at:i) }
        else { paths.insert(file.path,at:0) }
        #if !LUMA_VERIFY
        UserDefaults.standard.set(paths,forKey:key)
        #endif
    }
}

extension Studio: NSOpenSavePanelDelegate {
    func droppable(_ sender:NSDraggingInfo) -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey:Any] = [.urlReadingFileURLsOnly:true]
        guard let urls = sender.draggingPasteboard.readObjects(forClasses:[NSURL.self],options:options) as? [URL] else { return [] }
        return permitted(urls) ? urls : []
    }

    func permitted(_ urls: [URL]) -> Bool {
        guard !urls.isEmpty else { return false }
        if urls.contains(where:{ $0.hasDirectoryPath }) { return urls.count == 1 }
        return urls.contains(where:Folder.accepts)
    }
    func panel(_ sender: Any,validate url: URL) throws {
        guard let panel = sender as? NSOpenPanel, panel.urls.count > 1,
              panel.urls.contains(where: { $0.hasDirectoryPath }) else { return }
        throw NSError(domain:"Luma.Open",code:1,userInfo:[NSLocalizedDescriptionKey:"请选择一个文件夹，或同时选择多张图片。"])
    }
    func choose(folderOnly: Bool = false) {
        guard let window, window.attachedSheet == nil else { return }
        let dialog = NSOpenPanel()
        dialog.canChooseFiles = !folderOnly
        dialog.canChooseDirectories = true
        dialog.allowsMultipleSelection = !folderOnly
        dialog.canCreateDirectories = false
        dialog.delegate = self
        dialog.prompt = "打开"
        dialog.message = folderOnly ? "选择图片所在的文件夹" : "打开图片或文件夹。多选时只浏览选中的图片。"
        if let directory = browser.directory { dialog.directoryURL = directory }
        if !folderOnly {
            dialog.allowedContentTypes = Folder.extensions.compactMap { UTType(filenameExtension:$0) }
        }
        dialog.beginSheetModal(for:window) { [weak self] response in
            guard let self, response == .OK else { return }
            if self.browser.needsAccess, let directory = self.browser.directory,
               dialog.urls.count == 1, dialog.urls.first?.standardizedFileURL.path == directory.standardizedFileURL.path {
                self.browser.reload()
            } else { self.open(dialog.urls) }
        }
    }
    func toggleFavorite() {
        guard let file = state.current else { return }
        favorites.toggle(file)
        refresh()
    }
    func revealFile() {
        guard let file = state.current else { return }
        NSWorkspace.shared.activateFileViewerSelecting([file])
    }
    func share() {
        guard let file = state.current, let source = buttons["share"] else { return }
        let picker = NSSharingServicePicker(items:[file])
        sharing = picker
        picker.show(relativeTo:source.bounds,of:source,preferredEdge:.maxY)
    }

    func toolbarButtons() {
        if let file = state.current {
            let saved = favorites.contains(file)
            icon("favorite",headerSlot(3),saved ? "heart.fill" : "heart",
                 saved ? "取消收藏  ⌘D" : "收藏  ⌘D",color:saved ? Ink.mint : Ink.text,size:19) { [weak self] in
                self?.toggleFavorite()
            }
            infoButton()
            icon("share",headerSlot(1),"square.and.arrow.up","分享原图",size:18) { [weak self] in self?.share() }
        }
        icon("more",headerSlot(0),"ellipsis.circle","更多",size:19) { [weak self] in
            guard let self,let more = self.buttons["more"] else { return }
            self.commands.more().popUp(positioning:nil,at:NSPoint(x:more.bounds.maxX-209,y:more.bounds.maxY+6),in:more)
        }
    }

    func warningControl() {
        let msg = browser.warning ?? ""
        let directory = browser.needsAccess
        let width = min(430,textWidth(msg,typeface(13,.medium))+70)
        let bounds = CGRect(x:(bodyWidth-width)/2,y:header.maxY+12,width:width,height:36)
        button("warning",bounds,msg,action:{ [weak self] in self?.choose(folderOnly:directory) }) { r in
            r.box(Ink.well,10,stroke:Ink.hair)
            label(msg,r.insetBy(dx:16,dy:0),13,Ink.title,.medium)
            symbol("chevron.right",CGRect(x:r.width-36,y:0,width:28,height:r.height),12,Ink.mint)
        }
    }

    func drawWelcome() {
        let center = bounds.midY
        Art.drawLogo(CGRect(x:bounds.midX-49,y:center-136,width:98,height:98))
        label("Luma",bounds.centered(440,47).offsetBy(dx:0,dy:0),32,Ink.title,.semibold,align:.center,sora:true)
        let message = browser.scanning ? "正在读取文件夹…" : browser.warning ?? "将图片或文件夹拖到这里"
        label(message,bounds.centered(580,26).offsetBy(dx:0,dy:44),16,Ink.secondary,.regular,align:.center)
        if !browser.scanning {
            label("也可以按 ⌘O 打开",bounds.centered(420,23).offsetBy(dx:0,dy:154),12,Ink.faint,align:.center)
        }
    }

    func welcomeButtons() {
        let rect = bounds.centered(204,42).offsetBy(dx:0,dy:103)
        button("open",rect,"打开图片或文件夹  ⌘O",hover:false,action:{ [weak self] in self?.choose() }) { area in
            area.box(Ink.mint,12)
            symbol("folder",CGRect(x:22,y:0,width:24,height:area.height),16,Ink.dark,weight:.medium)
            label("打开图片或文件夹…",CGRect(x:54,y:0,width:144,height:area.height),15,Ink.dark,.semibold)
        }
    }

    func dropIndicator() {
        let r = CGRect(x:bounds.midX-116,y:header.maxY+14,width:232,height:43)
        let b = button("drop",r,"松开打开",hover:false,action:{}) { r in
            r.box(Ink.dark,11,stroke:Ink.mint)
            label("松开以打开图片或文件夹",r,14,Ink.mint,.medium,align:.center)
        }
        if subviews.last !== b { addSubview(b,positioned:.above,relativeTo:nil) }
    }
}
