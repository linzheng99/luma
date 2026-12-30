import AppKit
import LumaKit

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    lazy var window = ViewerWindow()

    func applicationWillFinishLaunching(_ notification: Notification) {
        Art.register()
        window.studio.commands.install()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if LUMA_VERIFY
        guard let path = ProcessInfo.processInfo.environment["LUMA_TEST_ROOT"], path.hasPrefix("/"),
              FileManager.default.fileExists(atPath:path + "/Kamakura/Kamakura_04.jpg") else { exit(2) }
        window.setFrameOrigin(NSPoint(x:-4000,y:-4000))
        window.orderBack(nil)
        Task { @MainActor in
            await Verification.run(window, root:URL(fileURLWithPath:path,isDirectory:true))
        }
        #else
        window.reveal()
        #endif
    }

    func application(_ sender: NSApplication, open urls: [URL]) {
        #if !LUMA_VERIFY
        window.studio.open(urls)
        window.reveal()
        #endif
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { true }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        window.reveal()
        return true
    }
}

MainActor.assumeIsolated {
    let application = NSApplication.shared
    let delegate = AppDelegate()
    #if LUMA_VERIFY
    application.setActivationPolicy(.accessory)
    #else
    application.setActivationPolicy(.regular)
    #endif
    application.delegate = delegate
    withExtendedLifetime(delegate) { application.run() }
}
