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
        window.title = L10n.name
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
        displayDashboard(size: size)
        window.center()
        #if !CHECK
        window.setFrameAutosaveName("CodexUsageDashboard")
        #endif
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        store.start()
    }

    private func displayDashboard(size: NSSize) {
        let dashboard = DashboardView(store: store).environment(\.locale, L10n.locale)
        let hosting = NSHostingView(rootView: dashboard)
        hosting.safeAreaRegions = []
        hosting.sizingOptions = []
        hosting.frame = NSRect(origin:.zero,size:size)
        window.contentView = hosting
    }

    @objc private func changeLanguage(_ item: NSMenuItem) {
        guard let raw = item.representedObject as? String,
              let language = AppLanguage(rawValue: raw), language != L10n.language else { return }
        L10n.language = language
        #if !CHECK
        UserDefaults.standard.set(raw, forKey: AppLanguage.key)
        #endif
        window.title = L10n.name
        store.message = nil
        store.sheet = nil
        displayDashboard(size: window.contentView?.bounds.size ?? window.frame.size)
        buildMenu()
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
        let app = submenu(L10n.name)
        app.addItem(withTitle:L("关于 Codex 用量", "About Codex Usage"),action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        app.addItem(withTitle:L("统计说明", "Usage Guide"),action:#selector(help),keyEquivalent:"/").target = self
        app.addItem(.separator())
        app.addItem(withTitle:L("隐藏 Codex 用量", "Hide Codex Usage"),action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        app.addItem(withTitle:L("退出 Codex 用量", "Quit Codex Usage"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let file = submenu(L("文件", "File"))
        file.addItem(withTitle:L("导出 CSV…", "Export CSV…"),action:#selector(exportCSV),keyEquivalent:"e").target = self
        file.addItem(withTitle:L("关闭窗口", "Close Window"),action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        let edit = submenu(L("编辑", "Edit"))
        for (title,key,action) in [(L("撤销", "Undo"),"z","undo:"),(L("剪切", "Cut"),"x","cut:"),(L("拷贝", "Copy"),"c","copy:"),
                                   (L("粘贴", "Paste"),"v","paste:"),(L("全选", "Select All"),"a","selectAll:")] {
            edit.addItem(withTitle:title,action:NSSelectorFromString(action),keyEquivalent:key)
        }
        let view = submenu(L("显示", "View"))
        view.addItem(withTitle:L("立即刷新", "Refresh"),action:#selector(refresh),keyEquivalent:"r").target = self
        view.addItem(withTitle:L("自定义日期…", "Date Range…"),action:#selector(calendar),keyEquivalent:"d").target = self
        view.addItem(withTitle:L("用量回顾…", "Usage Recap…"),action:#selector(recap),keyEquivalent:"y").target = self
        let choices = NSMenu(title:L("玻璃外观", "Glass Appearance"))
        for choice in DashboardGlass.allCases {
            let item = choices.addItem(withTitle:choice.name,action:#selector(switchGlass(_:)),keyEquivalent:"")
            item.target = self
            item.representedObject = choice.rawValue
            item.state = choice == store.surface ? .on : .off
        }
        view.addItem(withTitle:choices.title,action:nil,keyEquivalent:"").submenu = choices
        let languages = NSMenu(title:L("语言", "Language"))
        for option in AppLanguage.allCases {
            let item = languages.addItem(withTitle: option.title, action: #selector(changeLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = option.rawValue
            item.state = option == L10n.language ? .on : .off
        }
        view.addItem(withTitle:languages.title,action:nil,keyEquivalent:"").submenu = languages
        let windows = submenu(L("窗口", "Window"))
        windows.addItem(withTitle:L("最小化", "Minimize"),action:#selector(NSWindow.performMiniaturize(_:)),keyEquivalent:"m")
        windows.addItem(withTitle:L("缩放", "Zoom"),action:#selector(NSWindow.performZoom(_:)),keyEquivalent:"")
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
