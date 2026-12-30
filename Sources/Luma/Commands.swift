import AppKit
import LumaKit

@MainActor final class Commands: NSObject, NSMenuItemValidation, NSMenuDelegate {
    unowned let studio: Studio
    init(_ studio:Studio) { self.studio = studio }
    private enum Item: String {
        case open, folder, reload, reveal, favorite, share, info, preview, grid, compare, fit, original, rotate, minus, plus
        case previous, next, full, immersion, copyName
        var name: String {
            switch self {
            case .open: return "打开…"
            case .folder: return "打开文件夹…"
            case .reload: return "重新读取"
            case .reveal: return "在访达中显示"
            case .favorite: return "收藏"
            case .share: return "分享原图…"
            case .info: return "图片信息"
            case .preview: return "预览"
            case .grid: return "网格"
            case .compare: return "对比"
            case .fit: return "适应窗口"
            case .original: return "原始大小"
            case .rotate: return "顺时针旋转"
            case .minus: return "缩小"
            case .plus: return "放大"
            case .previous: return "上一张"
            case .next: return "下一张"
            case .full: return "进入全屏幕"
            case .immersion: return "沉浸预览"
            case .copyName: return "复制文件名"
            }
        }
        var shortcut: String {
            switch self {
            case .open: return "o"
            case .folder: return "o"
            case .reload: return "r"
            case .reveal: return "r"
            case .favorite: return "d"
            case .info: return "i"
            case .preview: return "1"
            case .grid: return "2"
            case .compare: return "3"
            case .fit: return "0"
            case .original: return "9"
            case .rotate: return "l"
            case .minus: return "-"
            case .plus: return "="
            case .previous: return "["
            case .next: return "]"
            case .full: return "f"
            case .copyName: return "c"
            default: return ""
            }
        }
    }
    private func append(_ items: [Item?], to menu: NSMenu) {
        for action in items {
            guard let action else { menu.addItem(.separator()); continue }
            let line = menu.addItem(withTitle:action.name,action:#selector(performCommand(_:)),keyEquivalent:action.shortcut)
            line.representedObject = action.rawValue
            line.target = self
            if action == .folder || action == .reveal || action == .copyName { line.keyEquivalentModifierMask = [.command,.shift] }
            if action == .full { line.keyEquivalentModifierMask = [.command,.control] }
        }
    }
    private func addFavorites(to menu:NSMenu) {
        let item = menu.addItem(withTitle:"我的收藏",action:nil,keyEquivalent:"")
        let favorites = NSMenu(title:"我的收藏")
        favorites.delegate = self
        menu.setSubmenu(favorites,for:item)
        menuNeedsUpdate(favorites)
    }
    func menuNeedsUpdate(_ menu:NSMenu) {
        menu.removeAllItems()
        let list = studio.favorites.files
        if list.isEmpty { menu.addItem(withTitle:"尚未收藏图片",action:nil,keyEquivalent:"") }
        let names = Dictionary(grouping:list,by:{ $0.lastPathComponent })
        for url in list {
            let name = url.lastPathComponent
            let title = names[name]?.count == 1 ? name : name+"  ·  "+url.deletingLastPathComponent().lastPathComponent
            let item = menu.addItem(withTitle:title,action:#selector(openFavorite(_:)),keyEquivalent:"")
            item.target = self
            item.representedObject = url
            item.toolTip = url.path
            if studio.state.current == url { item.state = .on }
        }
    }
    @objc private func openFavorite(_ sender:NSMenuItem) {
        guard let file = sender.representedObject as? URL else { return }
        studio.open([file])
    }
    func install() {
        let main = NSMenu(title:"主菜单")
        func group(_ title: String) -> NSMenu {
            let menu = NSMenu(title:title)
            let item = main.addItem(withTitle:title,action:nil,keyEquivalent:"")
            main.setSubmenu(menu,for:item)
            return menu
        }
        let app = group("Luma")
        app.addItem(withTitle:"关于 Luma",action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        app.addItem(.separator())
        let services = NSMenu(title:"服务")
        app.setSubmenu(services,for:app.addItem(withTitle:"服务",action:nil,keyEquivalent:""))
        NSApp.servicesMenu = services
        app.addItem(.separator())
        app.addItem(withTitle:"隐藏 Luma",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        let others = app.addItem(withTitle:"隐藏其他",action:#selector(NSApplication.hideOtherApplications(_:)),keyEquivalent:"h")
        others.keyEquivalentModifierMask = [.command,.option]
        app.addItem(withTitle:"全部显示",action:#selector(NSApplication.unhideAllApplications(_:)),keyEquivalent:"")
        app.addItem(.separator())
        app.addItem(withTitle:"退出 Luma",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let file = group("文件")
        append([.open,.folder,.reload,nil,.reveal,.copyName,.favorite],to:file)
        addFavorites(to:file)
        append([.share,nil],to:file)
        file.addItem(withTitle:"关闭窗口",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        let view = group("显示")
        append([.preview,.grid,.compare,nil,.previous,.next,nil,.info,.immersion,nil,
                .plus,.minus,.original,.fit,.rotate,nil,.full],to:view)
        let win = group("窗口")
        win.addItem(withTitle:"最小化",action:#selector(NSWindow.performMiniaturize(_:)),keyEquivalent:"m")
        win.addItem(withTitle:"缩放",action:#selector(NSWindow.performZoom(_:)),keyEquivalent:"")
        win.addItem(.separator())
        win.addItem(withTitle:"全部移到前面",action:#selector(NSApplication.arrangeInFront(_:)),keyEquivalent:"")
        NSApp.windowsMenu = win
        NSApp.mainMenu = main
    }
    func more() -> NSMenu {
        let menu = NSMenu(title:"更多")
        append([.open,.folder,nil],to:menu)
        addFavorites(to:menu)
        if studio.state.current != nil {
            append([.reveal,.copyName,.reload,nil,.rotate,.original,.fit,nil,.full],to:menu)
        }
        return menu
    }
    private func action(_ item:NSMenuItem) -> Item? {
        guard let id = item.representedObject as? String else { return nil }
        return Item(rawValue:id)
    }
    func validateMenuItem(_ menuItem:NSMenuItem) -> Bool {
        guard let command = action(menuItem) else { return true }
        let state = studio.state
        let loaded = state.current != nil
        switch command {
        case .open,.folder: return studio.window?.attachedSheet == nil
        case .reload: return loaded || studio.browser.directory != nil
        case .full:
            menuItem.title = studio.window?.styleMask.contains(.fullScreen) == true ? "退出全屏幕" : command.name
            return true
        case .favorite:
            menuItem.title = (state.current.map(studio.favorites.contains) ?? false) ? "取消收藏" : "收藏"
        case .share: return loaded && !studio.immersive
        case .immersion: menuItem.state = studio.immersive ? .on : .off
        case .info: menuItem.state = studio.inspecting ? .on : .off
        case .grid,.compare,.preview:
            let mode:DisplayMode = command == .grid ? .grid : command == .compare ? .compare : .preview
            menuItem.state = state.mode == mode && loaded ? .on : .off
            return loaded && (mode != .compare || state.files.count >= 2)
        case .fit,.original,.rotate,.minus,.plus:
            return !studio.isGrid && studio.active.info != nil
        case .previous,.next:
            var test = state
            test.step(command == .next ? 1 : -1)
            return test.index != state.index
        default: break
        }
        return loaded
    }

    @objc private func performCommand(_ item:NSMenuItem) {
        guard let command = action(item),validateMenuItem(item) else { return }
        switch command {
        case .open: studio.choose()
        case .folder: studio.choose(folderOnly:true)
        case .reload: studio.browser.reload()
        case .reveal: studio.revealFile()
        case .copyName: if let file = studio.state.current { studio.clipboard(file.lastPathComponent) }
        case .favorite: studio.toggleFavorite()
        case .share: studio.share()
        case .info: studio.leaveImmersion(); studio.toggleInfo()
        case .preview: studio.leaveImmersion(); studio.browser.show(.preview)
        case .grid: studio.browser.show(.grid)
        case .compare: studio.browser.show(.compare)
        case .fit: studio.active.fit()
        case .original: studio.active.original()
        case .rotate: studio.active.rotate()
        case .minus: studio.active.zoomByStep(-1)
        case .plus: studio.active.zoomByStep(1)
        case .previous: studio.browser.step(-1)
        case .next: studio.browser.step(1)
        case .full: studio.window?.toggleFullScreen(nil)
        case .immersion: studio.toggleImmersion()
        }
    }
}
