import AppKit
import LumaKit

extension Studio {
    var comparing: Bool { state.mode == .compare }
    var inactive: PhotoView { active === secondary ? primary : secondary }

    func bind(_ photo: PhotoView) {
        photo.picked = { [weak self] url, p in self?.pick(url,at:p) }
        photo.updated = { [weak self] in self?.refresh() }
        photo.active = { [weak self,weak photo] in
            guard let self, self.comparing, let photo, photo !== self.active else { return }
            self.browser.select(self.state.pair[photo === self.primary ? 0 : 1])
        }
        photo.cameraMoved = { [weak self, weak photo] camera in
            guard let self, let photo else { return }
            if self.comparing && self.linked { (photo === self.primary ? self.secondary : self.primary).match(camera) }
            self.refresh()
        }
    }

    func presentPair(_ items: [URL], reset: Bool) {
        if !reset, let first = items.first, secondary.url == first {
            let saved = primary
            primary = secondary
            secondary = saved
        }
        let a = items.first
        let b = items.count > 1 ? items[1] : nil
        let changedA = primary.url != a
        let changedB = secondary.url != b
        primary.present(a,reset:reset)
        secondary.present(b,reset:reset)
        if linked && comparing {
            if changedA { primary.match(secondary.camera) }
            else if changedB { secondary.match(primary.camera) }
        }
    }

    func placePhotos() {
        let width = floor((stage.width-10)/2)
        let frame = CGRect(x:stage.minX,y:stage.minY,width:width,height:stage.height)
        primary.isHidden = state.current == nil || isGrid
        primary.frame = comparing ? frame : stage
        secondary.isHidden = !comparing
        if comparing { secondary.frame = frame.offsetBy(dx:width+10,dy:0) }
    }

    func toggleLink() {
        linked.toggle()
        if linked { inactive.match(active.camera) }
        refresh()
    }

    func compareControls() {
        let y = footer.midY-17
        let link = linked
        let color = link ? Ink.mint : Ink.secondary
        button("link",footer.centered(132,34),"同步或独立缩放与平移",action:{ [weak self] in self?.toggleLink() }) { area in
            symbol(link ? "link" : "link.badge.plus",CGRect(x:12,y:0,width:28,height:area.height),17,color)
            label(link ? "同步缩放" : "独立缩放",CGRect(x:47,y:0,width:78,height:area.height),14.5,color,.semibold)
        }
        icon("swap",CGRect(x:footer.maxX-245,y:y,width:36,height:34),"arrow.left.arrow.right","交换 A 和 B  X") {
            [weak self] in self?.browser.swap()
        }
        let usable = footer.midX - 99
        let width = min(190,floor(usable/2))
        for (i,index) in state.pair.enumerated() {
            let name = state.files[index].lastPathComponent
            let letter = i == 0 ? "A" : "B"
            let active = i == state.side
            let r = CGRect(x:18+CGFloat(i)*width,y:y,width:width-4,height:34)
            button("side\(i)",r,"切换到 "+letter+" · "+name,action:{ [weak self] in
                self?.browser.select(index)
            }) { bounds in
                let tag = CGRect(x:4,y:6,width:22,height:22)
                tag.box(active ? Ink.mint : Ink.well,5,stroke:Ink.mint)
                label(letter,tag,13,active ? Ink.dark : Ink.mint,.bold,align:.center,sora:true)
                label(name,CGRect(x:35,y:0,width:bounds.width-40,height:bounds.height),13.5,active ? Ink.title : Ink.text,.medium)
            }
        }
        zoomControls()
    }
}
