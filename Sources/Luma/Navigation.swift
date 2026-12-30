import AppKit
import LumaKit

extension Studio {
    func toggleImmersion() {
        guard state.current != nil else { return }
        if immersive { leaveImmersion(); return }
        browser.show(.preview)
        resetSample()
        inspecting = false
        immersive = true
        primary.immersive = true
        refresh()
    }

    func leaveImmersion() {
        guard immersive else { return }
        immersive = false
        primary.immersive = false
        secondary.immersive = false
        refresh()
    }

    func handleKey(_ event:NSEvent) -> Bool {
        guard window?.attachedSheet == nil, event.type == .keyDown else { return false }
        let modifiers = event.modifierFlags.intersection([.command,.option,.control,.shift])
        if modifiers.contains(.command) {
            if event.charactersIgnoringModifiers == "+", !isGrid, active.info != nil {
                active.zoomByStep(1)
                return true
            }
            if modifiers == .command, event.charactersIgnoringModifiers == "c", inspecting, sampled != nil {
                copySample()
                return true
            }
            return false
        }
        guard modifiers.isEmpty else { return false }
        if event.keyCode == 53 {
            if event.isARepeat { return true }
            if primary.picking { togglePicker() }
            else if immersive { leaveImmersion() }
            else if inspecting { toggleInfo() }
            else if state.mode != .preview { browser.show(.preview) }
            else if window?.styleMask.contains(.fullScreen) == true { window?.toggleFullScreen(nil) }
            else { window?.performClose(nil) }
            return true
        }
        guard state.current != nil else { return false }
        switch event.keyCode {
        case 123: browser.step(-1)
        case 124: browser.step(1)
        case 125 where isGrid: browser.step(columns)
        case 126 where isGrid: browser.step(-columns)
        case 36,76:
            if isGrid || comparing { browser.show(.preview) } else { return false }
        case 49:
            if !event.isARepeat {
                if isGrid { browser.show(.preview) } else { toggleImmersion() }
            }
        case 7 where comparing:
            if !event.isARepeat { browser.swap() }
        case 48 where comparing:
            browser.select(state.pair[1-state.side])
        case 115 where !comparing: browser.select(0)
        case 119 where !comparing: browser.select(state.files.count-1)
        case 69 where !isGrid: active.zoomByStep(1)
        case 78 where !isGrid: active.zoomByStep(-1)
        default: return false
        }
        return true
    }
}
