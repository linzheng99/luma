import AppKit
import LumaKit

extension Studio {
    func setupSlider() {
        slider.minValue = 0
        slider.maxValue = 6
        slider.doubleValue = 4
        slider.trackFillColor = Ink.mint
        slider.target = self
        slider.isContinuous = true
        slider.action = #selector(sizeChanged)
        slider.toolTip = "调整缩略图大小"
        slider.setAccessibilityLabel("调整缩略图大小")
        slider.focusRingType = .none
        addSubview(slider)
        slider.isHidden = true
    }

    @objc func sizeChanged() {
        let count = 8 - Int(slider.doubleValue.rounded())
        if columns != count { columns = count; refresh() }
    }

    func drawGridFooter() {
        CGRect(x:0,y:footer.minY,width:bodyWidth,height:1).box(Ink.hair)
        let y = footer.midY - 14
        let folder = browser.directory?.lastPathComponent ?? "所选图片"
        let count = "  ·  \(state.files.count) 张"
        let maxFolder = max(55,footer.midX-220-textWidth(count,typeface(14)))
        let nameWidth = min(maxFolder,textWidth(folder,typeface(14,.medium))+3)
        symbol("folder",CGRect(x:20,y:y,width:28,height:28),17)
        label(folder,CGRect(x:55,y:y,width:nameWidth,height:28),14,Ink.title,.medium)
        label(count,CGRect(x:55+nameWidth,y:y,width:120,height:28),14,Ink.secondary)
        if let file = state.current {
            let name = file.lastPathComponent
            let w = min(footer.width*0.29,textWidth(name,typeface(14,.medium))+3)
            let x = (footer.midX - (w+30)/2).rounded()
            symbol("checkmark.circle.fill",CGRect(x:x,y:y,width:23,height:28),17,Ink.mint)
            label(name,CGRect(x:x+30,y:y,width:w,height:28),14,Ink.title,.medium)
        }
        symbol("photo",CGRect(x:bodyWidth-288,y:y,width:26,height:28),13)
        symbol("photo",CGRect(x:bodyWidth-51,y:y,width:26,height:28),19)
    }
}
