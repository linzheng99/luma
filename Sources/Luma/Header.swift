import AppKit
import LumaKit

extension Studio {
    var selectorRect: CGRect { header.centered(330,38) }

    func drawHeader() {
        header.box(Ink.bar)
        CGRect(x:0,y:header.maxY-0.5,width:header.width,height:0.5).box(Ink.hair)
        Art.drawLogo(CGRect(x:101,y:13,width:30,height:30))
        label("Luma",CGRect(x:140,y:0,width:94,height:header.height),20,Ink.title,.bold,sora:true)
        if state.current != nil { selectorRect.box(Ink.well,10,stroke:Ink.hair,line:0.75) }
    }

    func modeControls() {
        let names = ["预览","网格","对比"]
        let icons = ["photo","square.grid.2x2","rectangle.split.2x1"]
        let keys = ["preview","grid","compare"]
        let frame = selectorRect.insetBy(dx:3,dy:3)
        for mode in DisplayMode.allCases {
            let i = mode.rawValue
            let selected = state.mode == mode
            let r = CGRect(x:frame.minX + CGFloat(i)*108,y:frame.minY,width:108,height:frame.height)
            let title = names[i]
            let icon = icons[i]
            button(keys[i],r,title+"  ⌘\(i+1)",enabled:mode != .compare || state.files.count > 1,
                   hover:!selected,action:{ [weak self] in self?.browser.show(mode) }) { bounds in
                if selected { bounds.box(Ink.selected,7) }
                let color = selected ? Ink.mint : Ink.text
                symbol(icon,CGRect(x:18,y:0,width:26,height:bounds.height),17,color,weight:.regular)
                label(title,CGRect(x:50,y:0,width:45,height:bounds.height),15,color,selected ? .semibold : .medium)
            }
        }
    }
}
