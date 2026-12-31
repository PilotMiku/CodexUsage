import AppKit
import SwiftUI
import ScreenCaptureKit
import Combine

@MainActor enum NativeCheck {
    static let env = ProcessInfo.processInfo.environment
    static var testSize: NSSize {
        env["CODEX_USAGE_COMPACT"] == "1" ? NSSize(width: 880, height: 690) : NSSize(width: 1310, height: 804)
    }

    static func testLanguageMenu(_ window: NSWindow, _ store: DashboardStore) {
        let initial = L10n.language
        let query = store.query
        let summary = store.summary
        let size = window.contentView?.bounds.size
        for language in [AppLanguage.zh, .en, initial] {
            let submenus = NSApp.mainMenu?.items.compactMap(\.submenu).flatMap { $0.items.compactMap(\.submenu) }
            guard let menu = submenus?.first(where: { $0.title == L("语言", "Language") }),
                  let i = menu.items.firstIndex(where: { $0.representedObject as? String == language.rawValue })
            else { fatalError("Language menu missing") }
            menu.performActionForItem(at: i)
            precondition(L10n.language == language && window.title == L10n.name)
            precondition(store.query == query && store.summary == summary)
            precondition(window.contentView?.bounds.size == size)
            precondition(NSApp.mainMenu?.items.contains { $0.submenu?.title == L("显示", "View") } == true)
        }
        print("Language menu passed, filters and totals preserved")
    }

    // Only send test events inside the fixed-size check window.
    static func testClicks(_ window: NSWindow, _ store: DashboardStore) async {
        var eventNumber = 0
        var failures = 0
        func check(_ ok: Bool, _ name: String) {
            if !ok { failures += 1 }
            print(name, ok ? "OK" : "FAILED", store.query.period)
        }
        func click(_ x: CGFloat, _ y: CGFloat) async {
            let point = NSPoint(x: x, y: window.frame.height - y)
            for type in [NSEvent.EventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
                eventNumber += 1
                let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: eventNumber, clickCount: type == .mouseMoved ? 0 : 1,
                    pressure: type == .leftMouseDown ? 1 : 0)!
                NSApp.postEvent(event, atStart: false)
                try? await Task.sleep(for: .milliseconds(type == .leftMouseUp ? 155 : 22))
            }
        }
        await click(564, 38)
        check(store.query.period == "7" && store.summary?.days.count == 7, "Week tab")
        await click(646, 38)
        check(store.query.period == "30", "Month tab")
        if store.query.period != "30" {
            try? await Task.sleep(for: .milliseconds(700))
            await click(640, 38)
            check(store.query.period == "30", "Repeated after animation")
        }
        guard let result = store.summary, result.total.total > 0 else { exit(2) }
        await click(1080, 365)
        check(store.query.model == result.models.first?.key, "Model legend")
        store.filter { $0.model = "" }
        try? await Task.sleep(for: .milliseconds(200))
        await click(420, 450)
        check(!store.query.day.isEmpty, "Chart day")
        store.filter { $0.day = "" }
        try? await Task.sleep(for: .milliseconds(200))
        await click(169, 703)
        check(store.query.project == result.projects.first?.key, "Project row")
        store.filter { $0.project = "" }
        guard failures == 0 else { exit(2) }
        print("Native control clicks passed")
    }

    // Exercise actual mouse tracking, including motion between segments with the mouse still down.
    static func exerciseMotion(_ window: NSWindow, _ store: DashboardStore, filter: SCContentFilter,
                               config: SCStreamConfiguration, folder: URL) async throws {
        var sequence = 0
        func send(_ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat, to target: NSWindow) {
            sequence += 1
            let point = NSPoint(x: x, y: target.frame.height - y)
            let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: target.windowNumber,
                context: nil, eventNumber: sequence, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1)!
            NSApp.postEvent(event, atStart: false)
        }
        func click(_ x: CGFloat, _ y: CGFloat, in target: NSWindow) async throws {
            send(.leftMouseDown, x, y, to:target)
            try await Task.sleep(for:.milliseconds(55))
            send(.leftMouseUp, x, y, to:target)
        }
        func frame(_ number: Int) async throws {
            let cg = try await SCScreenshotManager.captureImage(contentFilter:filter,configuration:config)
            let scale = CGFloat(cg.width) / window.frame.width
            let crop = CGRect(x:450*scale,y:0,width:408*scale,height:76*scale)
            let image = NSBitmapImageRep(cgImage:cg.cropping(to:crop)!)
            try image.representation(using:.png,properties:[:])!.write(
                to:folder.appendingPathComponent("motion-\(number).png"))
        }
        try await frame(0)
        try await click(502,38,in:window)
        let started = ProcessInfo.processInfo.systemUptime
        for n in 1...10 {
            let delay = 0.066 * Double(n) - (ProcessInfo.processInfo.systemUptime - started)
            if delay > 0 { try await Task.sleep(for:.seconds(delay)) }
            try await frame(n)
        }
        precondition(store.query.period == "1" && store.summary?.days.count == 1)
        send(.leftMouseDown, 502, 38, to:window)
        try await Task.sleep(for:.milliseconds(250))
        try await frame(11)
        for x in stride(from:515,through:768,by:11) {
            send(.leftMouseDragged, CGFloat(x),38,to:window)
            try await Task.sleep(for:.milliseconds(17))
        }
        try await frame(12)
        precondition(store.query.period == "1", "Dragging committed early")
        send(.leftMouseUp,765,38,to:window)
        try await Task.sleep(for:.milliseconds(450))
        precondition(store.query.period == "all", "Release did not commit selection")
        try await frame(13)
        try await click(635,38,in:window)
        try await Task.sleep(for:.milliseconds(650))
        try await click(738,315,in:window)
        try await Task.sleep(for:.milliseconds(450))
        precondition(store.bars)
        try await click(1062,99,in:window)
        try await Task.sleep(for:.milliseconds(720))
        guard store.sheet == .recap, let sheet = window.attachedSheet else { throw CocoaError(.fileReadUnknown) }
        for _ in 1...4 {
            try await click(sheet.frame.width - 90, sheet.frame.height - 42,in:sheet)
            try await Task.sleep(for:.milliseconds(600))
        }
        print("Passed native release, drag preview, chart switch and recap opening")
    }

    // Compare the same card pixels before, during and just after a local pointer pass.
    // SwiftUI hover tracking consults the system pointer. Inject positions into the
    // same hover handler for ordered, repeatable captures without moving the user's mouse.
    static let testingHover = env["CODEX_USAGE_HOVER"] == "1"
    static let hoverPositions = PassthroughSubject<CGPoint, Never>()

    static func exerciseHover(filter: SCContentFilter,
                              config: SCStreamConfiguration, folder: URL) async throws {
        precondition(testSize == NSSize(width: 1310, height: 804))
        let theme = env["CODEX_USAGE_APPEARANCE"] == "dark" ? "dark" : "light"
        let steps: [(String, CGFloat, CGFloat)] = [
            ("baseline", 180, 105), ("left", 72, 183), ("right", 271, 183),
            ("neighbor", 407, 183), ("exit", 407, 105)
        ]
        for (name, x, y) in steps {
            hoverPositions.send(CGPoint(x:x, y:y))
            try await Task.sleep(for: .milliseconds(name == "exit" ? 60 : 140))
            let cg = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
            let scale = CGFloat(cg.width) / testSize.width
            let bounds = CGRect(x: 16 * scale, y: 132 * scale, width: 1262 * scale, height: 142 * scale)
            guard let strip = cg.cropping(to: bounds),
                  let png = NSBitmapImageRep(cgImage: strip).representation(using: .png, properties: [:])
            else { throw CocoaError(.fileWriteUnknown) }
            try png.write(to: folder.appendingPathComponent("hover-\(theme)-\(name).png"))
        }
        print("Captured", theme, "overview hover sequence")
    }

    static func configure(_ window: NSWindow, store: DashboardStore) {
        window.appearance = NSAppearance(named: env["CODEX_USAGE_APPEARANCE"] == "dark" ? .darkAqua : .aqua)
        DispatchQueue.main.asyncAfter(deadline: .now() + 50) { fatalError("Window test timed out") }
        store.didRefresh = {
            store.didRefresh = nil
            guard let data = store.snapshot, let result = store.summary else { fatalError("Missing snapshot") }
            precondition(result.days.count == 30)
            precondition(result.days.map(\.total).reduce(0,+) == result.total.total)
            precondition(result.models.map(\.total).reduce(0,+) == result.total.total)
            precondition(result.projects.map(\.total).reduce(0,+) == result.total.total)
            if let model = result.models.first {
                store.filter { $0.model = model.key }
                precondition(store.summary?.total.total == model.total)
                if let project = store.summary?.projects.first {
                    store.filter { $0.project = project.key }
                    precondition(store.summary?.total.total == project.total)
                    if let day = store.summary?.days.first(where: { $0.total > 0 }) {
                        store.filter { $0.day = day.key }
                        precondition(store.summary?.total.total == day.total)
                        precondition(Analytics.csv(data, store.query).contains(day.key))
                    }
                }
            }
            if env["CODEX_USAGE_SWITCH"] == "1" { testLanguageMenu(window, store) }
            if env["CODEX_USAGE_FILTERED"] != "1" {
                store.filter { $0 = UsageQuery() }
                precondition(store.summary == result)
            } else { store.bars = true }
            if let name = env["CODEX_USAGE_SHEET"] { store.sheet = DashboardSheet(rawValue: name) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
                let target = window
                guard let root = target.contentView?.superview, let output = CommandLine.arguments.dropFirst().first else {
                    fatalError("No native window or output path")
                }
                root.layoutSubtreeIfNeeded()
                target.displayIfNeeded()
                Task { @MainActor in
                    do {
                        if env["CODEX_USAGE_CLICK_TEST"] == "1" {
                            await testClicks(window, store)
                            try await Task.sleep(for: .milliseconds(450))
                        }
                        // Only this process's test window. Never request desktop content.
                        let appContent = try await SCShareableContent.currentProcess
                        guard let own = appContent.windows.first(where: { $0.windowID == target.windowNumber })
                            else { fatalError("Test window missing") }
                        let filter = SCContentFilter(desktopIndependentWindow: own)
                        let config = SCStreamConfiguration()
                        config.width = Int(root.bounds.width * target.backingScaleFactor)
                        config.height = Int(root.bounds.height * target.backingScaleFactor)
                        config.showsCursor = false
                        config.ignoreShadowsSingleWindow = true
                        let folder = URL(fileURLWithPath:output).deletingLastPathComponent()
                        if testingHover {
                            try await exerciseHover(filter:filter, config:config, folder:folder)
                            NSApp.terminate(nil)
                            return
                        }
                        if env["CODEX_USAGE_MOTION"] == "1" {
                            try await exerciseMotion(window,store,filter:filter,config:config,folder:folder)
                        }
                        if env["CODEX_USAGE_CARD"] == "1", let year = Int(data.today.prefix(4)) {
                            let annual = Recap(data, year:year, query:store.query)
                            let card = RecapCard(report:annual,year:year)
                            guard let png = card.png(), let rep = NSBitmapImageRep(data:png),
                                  rep.pixelsWide == 1200, rep.pixelsHigh == 1560 else { fatalError("Card size") }
                            let dest = folder.appendingPathComponent("Codex-\(year)-recap.png")
                            try png.write(to:dest)
                            print("Card exported", dest.path)
                        }
                        let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
                        let rep = NSBitmapImageRep(cgImage: image)
                        guard let png = rep.representation(using: .png, properties: [:]) else { fatalError("PNG failed") }
                        try png.write(to: URL(fileURLWithPath: output))
                        print("SwiftUI check passed · \(data.sessions.count) sessions · \(result.models.count) models · \(result.projects.count) projects · \(root.bounds.size) · \(output)")
                        store.sheet = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { NSApp.terminate(nil) }
                    } catch { fatalError(error.localizedDescription) }
                }
            }
        }
    }
}
