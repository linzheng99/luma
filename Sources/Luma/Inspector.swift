import AppKit
import LumaKit

extension Studio {
    var inspectorWidth: CGFloat { min(336,max(266,floor(bounds.width*0.29))) }
    var inspector: CGRect {
        CGRect(x:bodyWidth,y:header.maxY,width:inspectorWidth,height:bounds.height-header.maxY)
    }
    func headerSlot(_ index: Int) -> CGRect {
        CGRect(x:bounds.width-52-CGFloat(index)*46,y:header.midY-18,width:36,height:36)
    }
    func infoButton() {
        icon("info",headerSlot(2),"info.circle","图片信息  ⌘I",color:inspecting ? Ink.mint : Ink.text,size:20) {
            [weak self] in self?.toggleInfo()
        }
    }
    func toggleInfo() {
        guard state.current != nil else { return }
        if state.mode != .preview { browser.show(.preview) }
        inspecting.toggle()
        if !inspecting { resetSample() }
        refresh()
    }
    func resetSample() {
        sampleID = UUID()
        primary.picking = false
        secondary.picking = false
        sampled = nil
        copied = false
        sampleStatus = "点击吸管取色"
    }
    func togglePicker() {
        primary.picking.toggle()
        copied = false
        sampleStatus = primary.picking ? "在图片中点选颜色" : "点击吸管取色"
        refresh()
    }
    func pick(_ url: URL, at point: CGPoint) {
        guard inspecting, primary.picking else { return }
        let id = UUID()
        sampleID = id
        copied = false
        sampleStatus = "取色中…"
        sampled = nil
        refresh()
        pipeline.sample(url,at:point) { [weak self] result in
            guard let self, self.sampleID == id, self.state.current == url, self.inspecting else { return }
            switch result {
            case .success(let color): self.sampled = color
            case .failure: self.sampleStatus = "无法读取颜色"
            }
            self.refresh()
        }
    }
    func copySample() {
        guard let pixel = sampled else { return }
        clipboard(pixel.hex)
        copied = true
        refresh()
        let id = sampleID
        DispatchQueue.main.asyncAfter(deadline:.now()+1.25) { [weak self] in
            guard let self, self.sampleID == id else { return }
            self.copied = false
            self.refresh()
        }
    }

    func inspectorControls() {
        let x = inspector.minX+24, y = inspector.minY
        let right = inspector.maxX - 51
        icon("closeInfo",CGRect(x:right,y:y+15,width:34,height:34),"xmark","关闭图片信息",color:Ink.secondary,size:14) {
            [weak self] in self?.toggleInfo()
        }
        for bg in Backdrop.allCases {
            let chosen = primary.backdrop == bg
            let r = CGRect(x:x-3+CGFloat(bg.rawValue)*51,y:y+302,width:44,height:44)
            button("bg\(bg.rawValue)",r,bg.title,hover:false,action:{ [weak self] in
                self?.primary.backdrop = bg
                self?.secondary.backdrop = bg
                self?.refresh()
            }) { rect in
                let swatch = rect.centered(36,36)
                swatch.box(bg.color,18,stroke:Ink.secondary.withAlphaComponent(0.65),line:0.8)
                if chosen { rect.centered(42,42).border(Ink.mint,21,line:2) }
            }
        }
        icon("picker",CGRect(x:right,y:y+384,width:34,height:34),"eyedropper",
             primary.picking ? "结束取色  Esc" : "从原图取色",
             color:primary.picking ? Ink.mint : Ink.text,enabled:primary.info != nil) { [weak self] in self?.togglePicker() }
        icon("copy",CGRect(x:right,y:y+430,width:34,height:34),copied ? "checkmark" : "square.on.square",
             copied ? "已复制" : "复制 HEX 色值",color:copied ? Ink.mint : Ink.text,size:17,enabled:sampled != nil) {
            [weak self] in self?.copySample()
        }
    }

    func drawInspector() {
        let panel = inspector
        panel.box(Ink.inspector)
        CGRect(x:panel.minX,y:panel.minY,width:1,height:panel.height).box(Ink.hair)
        let x = panel.minX+24, y = panel.minY, width = panel.width-48
        func row(_ dy: CGFloat, _ height: CGFloat = 30) -> CGRect {
            CGRect(x:x,y:y+dy,width:width,height:height)
        }
        label("图片信息",row(17),20,Ink.title,.semibold)
        let captions = ["格式","尺寸","大小","色彩空间","透明通道"]
        var values = [String](repeating:"—",count:5)
        if let info = primary.info {
            values = [info.format,info.dimensions+" px",byteSize(info.bytes),info.profile,info.alpha ? "有" : "无"]
        }
        let pad = floor(width*0.39)
        for (i,title) in captions.enumerated() {
            let r = row(66+CGFloat(i)*32)
            label(title,r,14,Ink.secondary,.medium)
            label(values[i],CGRect(x:r.minX+pad,y:r.minY,width:r.width-pad,height:r.height),14,Ink.title,.medium)
        }
        row(242,1).box(Ink.hair)
        label("背景",row(263),17,Ink.title,.semibold)
        row(367,1).box(Ink.hair)
        label("取色",row(386),17,Ink.title,.semibold)
        let spot = CGRect(x:x,y:y+434,width:26,height:26)
        let color = sampled.map { NSColor(($0.red << 16) | ($0.green << 8) | $0.blue) }
        spot.box(color ?? Backdrop.pattern,6,stroke:Ink.hair,line:0.75)
        let message = CGRect(x:x+39,y:y+430,width:width-80,height:34)
        label(sampled?.hex ?? sampleStatus,message,14,sampled == nil ? Ink.secondary : Ink.title,.medium,mono:sampled != nil)
        if let pixel = sampled, pixel.alpha < 255 {
            label("不透明度  \(Int((Double(pixel.alpha) / 2.55).rounded()))%",row(468),12,Ink.secondary)
        }
    }
}
