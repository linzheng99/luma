import AppKit
import LumaKit

extension Studio {
    // Reserve both chevrons and a gap before the rotation button even when the
    // inspector is wide. Use a fixed digit budget to avoid movement on each step.
    var positionRect: CGRect {
        let count = state.files.count
        let font = NSFont.monospacedDigitSystemFont(ofSize:13.5,weight:.medium)
        let width = max(80,textWidth("\(count) / \(count)",font)+12)
        let x = min(footer.midX-width/2,footer.maxX-244-10-34-width)
        return CGRect(x:floor(x),y:footer.midY-13,width:width,height:26)
    }

    func previewControls() {
        let y = footer.midY - 17
        let loaded = active.info != nil
        if state.files.count > 1 {
            icon("previous", CGRect(x:positionRect.minX-34,y:y,width:34,height:34),"chevron.left","上一张  ←",
                 size:15, enabled:state.index > 0) { [weak self] in self?.browser.step(-1) }
            icon("next", CGRect(x:positionRect.maxX,y:y,width:34,height:34),"chevron.right","下一张  →",
                 size:15, enabled:state.index+1 < state.files.count) { [weak self] in self?.browser.step(1) }
        }
        let origin = footer.maxX - 244
        icon("rotate",CGRect(x:origin,y:y,width:34,height:34),"rotate.right","顺时针旋转  ⌘L",
             enabled:loaded) { [weak self] in self?.active.rotate() }
        zoomControls()
    }

    func zoomControls() {
        let x = footer.maxX - 244
        let y = footer.midY - 17
        let loaded = active.info != nil
        icon("minus",CGRect(x:x+61,y:y,width:34,height:34),"minus","缩小  ⌘−",size:17,enabled:loaded) {
            [weak self] in self?.active.zoomByStep(-1)
        }
        let percent = loaded ? scaleLabel : "—"
        button("original",CGRect(x:x+97,y:y,width:60,height:34),"原始大小  ⌘9",enabled:loaded,action:{
            [weak self] in self?.active.original()
        }) { r in label(percent,r,13.5,Ink.title,.medium,align:.center,mono:true) }
        icon("plus",CGRect(x:x+159,y:y,width:34,height:34),"plus","放大  ⌘+",size:17,enabled:loaded) {
            [weak self] in self?.active.zoomByStep(1)
        }
        icon("fit",CGRect(x:x+196,y:y,width:34,height:34),"viewfinder","适应窗口  ⌘0",size:18,enabled:loaded) {
            [weak self] in self?.active.fit()
        }
    }

    var scaleLabel: String {
        let p = active.percent
        return p > 0 && p < 10 ? String(format:"%.1f%%",Double(p)) : String(format:"%.0f%%",Double(p))
    }

    func drawPreviewFooter() {
        let y = footer.midY - 13
        let n = state.files.count
        if n > 1 {
            label("\(state.index+1) / \(n)",positionRect,13.5,Ink.title,.medium,align:.center,mono:true)
        }
        let usable = (n > 1 ? positionRect.minX - 42 : footer.maxX - 250) - 22
        let name = state.current?.lastPathComponent ?? ""
        let maxName = textWidth(name,typeface(13.5,.semibold)) + 2
        var details = ""
        if let info = active.info {
            details = "  ·  \(info.dimensions)  ·  \(byteSize(info.bytes))"
            if textWidth(details,typeface(13)) > usable-88 { details = "  ·  \(info.dimensions)" }
            if textWidth(details,typeface(13)) > usable-75 { details = "" }
        }
        let length = min(maxName, max(0,usable-textWidth(details,typeface(13))-3))
        label(name,CGRect(x:22,y:y,width:length,height:26),13.5,Ink.title,.semibold)
        label(details,CGRect(x:22+length,y:y,width:usable-length,height:26),13,Ink.secondary)
    }

    func divider() {
        CGRect(x:footer.maxX-196,y:footer.midY-10,width:1,height:20).box(Ink.hair)
    }
}
