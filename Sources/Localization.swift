import Foundation

/// The app controls its own language. Never change the operating system's preferences.
enum AppLanguage: String, CaseIterable {
    case system, zh, en

    var title: String {
        switch self {
        case .system: L("跟随系统", "System Default")
        case .zh: "简体中文"
        case .en: "English"
        }
    }

    static let key = "DashboardLanguage"
    static func preferred(for languages: [String]) -> AppLanguage {
        for language in languages {
            let code = language.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first
            if code == "zh" { return .zh }
            if code == "en" { return .en }
        }
        return .en
    }
}

enum L10n {
    static var language: AppLanguage = {
        if let value = ProcessInfo.processInfo.environment["CODEX_USAGE_LANGUAGE"],
           let setting = AppLanguage(rawValue: value) { return setting }
        return UserDefaults.standard.string(forKey: AppLanguage.key).flatMap(AppLanguage.init) ?? .system
    }()

    private static let system = AppLanguage.preferred(for: Locale.preferredLanguages)
    static var isEnglish: Bool { (language == .system ? system : language) == .en }
    static var locale: Locale { Locale(identifier: isEnglish ? "en_US" : "zh_CN") }
    static var name: String { L("Codex 用量", "Codex Usage") }

    static func count(_ n: Int, _ singular: String, _ plural: String? = nil) -> String {
        let label = n == 1 ? singular : (plural ?? singular + "s")
        return n.formatted(.number.locale(Locale(identifier:"en_US"))) + " " + label
    }

    static func displayName(_ raw: String) -> String {
        guard isEnglish else { return raw }
        switch raw {
        case "未知模型": return "Unknown model"
        case "未标记目录": return "Unspecified directory"
        case "主目录": return "Home"
        default: return raw
        }
    }

    static func split(_ n: Double) -> (String, String) {
        let units: [(Double, String)] = isEnglish
            ? [(1e12,"T"), (1e9,"B"), (1e6,"M"), (1e3,"K")]
            : [(1e8,"亿"), (1e4,"万")]
        let (scale, unit) = units.first { abs(n) >= $0.0 } ?? (1, "")
        let format = FloatingPointFormatStyle<Double>.number.locale(locale)
            .grouping(scale == 1 ? .automatic : .never).precision(.fractionLength(0...2))
        return ((n / scale).formatted(format), unit)
    }

    static func compact(_ n: Double) -> String {
        let (value, unit) = split(n)
        return value + (unit.isEmpty || isEnglish ? "" : " ") + unit
    }
}

func L(_ chinese: @autoclosure () -> String, _ english: @autoclosure () -> String) -> String {
    L10n.isEnglish ? english() : chinese()
}
