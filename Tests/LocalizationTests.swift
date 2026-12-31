import Foundation

@main struct LocalizationTests {
    static func main() {
        precondition(AppLanguage.preferred(for: ["zh-Hans-CN", "en-US"]) == .zh)
        precondition(AppLanguage.preferred(for: ["fr-FR", "en-GB", "zh-CN"]) == .en)
        precondition(AppLanguage.preferred(for: ["zh_TW"]) == .zh)
        precondition(AppLanguage.preferred(for: []) == .en)
        let initial = L10n.language
        defer { L10n.language = initial }
        L10n.language = .en
        precondition(L10n.name == "Codex Usage" && L10n.count(1,"day") == "1 day")
        precondition(L10n.count(12,"day") == "12 days")
        precondition(L10n.compact(1200) == "1.2K")
        precondition(L10n.compact(4_720_000) == "4.72M")
        precondition(L10n.compact(1_000_000_000) == "1B")
        precondition(L10n.displayName("~/中文项目") == "~/中文项目")
        precondition(L10n.displayName("未知模型") == "Unknown model")
        L10n.language = .zh
        precondition(L10n.name == "Codex 用量")
        precondition(L10n.compact(4_720_000) == "472 万")
        precondition(L10n.compact(1_000_000_000) == "10 亿")
        precondition(L10n.displayName("未知模型") == "未知模型")
        print("Language selection, fallback, localized numbers and labels passed.")
    }
}
