import SwiftUI
import AppKit

@main
@MainActor
final class DashboardApp: NSObject, NSApplicationDelegate {
    private let store = DashboardStore()
    private var window: NSWindow!

    static func main() {
        let app = NSApplication.shared
        let delegate = DashboardApp()
        app.setActivationPolicy(.regular)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let file = Bundle.main.url(forResource: "Usage", withExtension: "icns"), let icon = NSImage(contentsOf: file) {
            NSApp.applicationIconImage = icon
        }
        buildMenu()
        let screen = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1440, height: 900)
        var size = NSSize(width: min(1390, screen.width - 54), height: min(920, screen.height - 52))
        #if CHECK
        size = NativeCheck.testSize
        #endif
        window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
        window.title = "Codex 用量"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.backgroundColor = .windowBackgroundColor
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 880, height: 540)
        window.collectionBehavior = [.fullScreenPrimary]
        store.window = window
        #if CHECK
        NativeCheck.configure(window, store: store)
        #endif
        let dashboard = DashboardView(store: store).environment(\.locale, Locale(identifier:"zh_CN"))
        let hosting = NSHostingView(rootView: dashboard)
        hosting.safeAreaRegions = []
        hosting.sizingOptions = []
        hosting.frame = NSRect(origin:.zero,size:size)
        window.contentView = hosting
        window.center()
        #if !CHECK
        window.setFrameAutosaveName("CodexUsageDashboard")
        #endif
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        store.start()
    }

    private func buildMenu() {
        let menu = NSMenu()
        func submenu(_ title: String) -> NSMenu {
            let item = NSMenuItem()
            menu.addItem(item)
            let sub = NSMenu(title: title)
            item.submenu = sub
            return sub
        }
        let app = submenu("Codex 用量")
        app.addItem(withTitle:"关于 Codex 用量",action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        app.addItem(withTitle:"统计说明",action:#selector(help),keyEquivalent:"/").target = self
        app.addItem(.separator())
        app.addItem(withTitle:"隐藏 Codex 用量",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        app.addItem(withTitle:"退出 Codex 用量",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let file = submenu("文件")
        file.addItem(withTitle:"导出 CSV…",action:#selector(exportCSV),keyEquivalent:"e").target = self
        file.addItem(withTitle:"关闭窗口",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        let edit = submenu("编辑")
        for (title,key,action) in [("撤销","z","undo:"),("剪切","x","cut:"),("拷贝","c","copy:"),
                                   ("粘贴","v","paste:"),("全选","a","selectAll:")] {
            edit.addItem(withTitle:title,action:NSSelectorFromString(action),keyEquivalent:key)
        }
        let view = submenu("显示")
        view.addItem(withTitle:"立即刷新",action:#selector(refresh),keyEquivalent:"r").target = self
        view.addItem(withTitle:"自定义日期…",action:#selector(calendar),keyEquivalent:"d").target = self
        view.addItem(withTitle:"用量回顾…",action:#selector(recap),keyEquivalent:"y").target = self
        let choices = NSMenu(title:"玻璃外观")
        for choice in DashboardGlass.allCases {
            let item = choices.addItem(withTitle:choice.name,action:#selector(switchGlass(_:)),keyEquivalent:"")
            item.target = self
            item.representedObject = choice.rawValue
            item.state = choice == store.surface ? .on : .off
        }
        view.addItem(withTitle:choices.title,action:nil,keyEquivalent:"").submenu = choices
        let windows = submenu("窗口")
        windows.addItem(withTitle:"最小化",action:#selector(NSWindow.performMiniaturize(_:)),keyEquivalent:"m")
        windows.addItem(withTitle:"缩放",action:#selector(NSWindow.performZoom(_:)),keyEquivalent:"")
        NSApp.windowsMenu = windows
        NSApp.mainMenu = menu
    }

    @objc private func switchGlass(_ item: NSMenuItem) {
        guard let raw = item.representedObject as? String, let value = DashboardGlass(rawValue:raw) else { return }
        store.surface = value
        item.menu?.items.forEach { $0.state = $0 === item ? .on : .off }
        #if !CHECK
        UserDefaults.standard.set(raw, forKey:DashboardGlass.key)
        #endif
    }
    @objc private func refresh() { store.refresh() }
    @objc private func recap() { if store.snapshot != nil { store.sheet = .recap } }
    @objc private func help() { store.sheet = .info }
    @objc private func calendar() { if store.snapshot != nil { store.sheet = .calendar } }
    @objc private func exportCSV() { store.exportCSV() }
    func applicationDidBecomeActive(_ notification: Notification) {
        if window != nil { store.refresh() }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
