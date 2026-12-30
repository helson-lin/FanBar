import Foundation

/// User-selectable language for the menu-bar app and its helper messages.
public enum FanBarLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case system
    case english
    case chinese
    case traditionalChinese
    case traditionalChineseTaiwan
    case japanese
    case russian
    case french
    case korean
    case german

    public static let preferenceKey = "fanbar.language"
    public static let defaultValue = FanBarLanguage.system.rawValue

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .system: "System"
        case .english: "English"
        case .chinese: "简体中文"
        case .traditionalChinese: "繁體中文"
        case .traditionalChineseTaiwan: "繁體中文（台灣）"
        case .japanese: "日本語"
        case .russian: "Русский"
        case .french: "Français"
        case .korean: "한국어"
        case .german: "Deutsch"
        }
    }

    /// The `.lproj` name used by bundle resources such as the widget's strings.
    public var localizationIdentifier: String {
        switch self {
        case .english: "en"
        case .chinese, .system: "zh-Hans"
        case .traditionalChinese: "zh-Hant"
        // The widget ships one zh-Hant.lproj; its strings already use Taiwan terms.
        case .traditionalChineseTaiwan: "zh-Hant"
        case .japanese: "ja"
        case .russian: "ru"
        case .french: "fr"
        case .korean: "ko"
        case .german: "de"
        }
    }

    /// Resolve the system option at lookup time so a preference change is
    /// reflected without rebuilding or replacing the app bundle.
    public static var current: FanBarLanguage {
        if let rawValue = UserDefaults.standard.string(forKey: preferenceKey),
           let stored = FanBarLanguage(rawValue: rawValue),
           stored != .system {
            return stored
        }

        return systemLanguage(
            languageCode: Locale.current.languageCode?.lowercased() ?? "en",
            preferredLanguageCode: preferredLanguageCode,
            prefersTraditionalScript: prefersTraditionalScript,
            prefersHongKongOrMacauUsage: prefersHongKongOrMacauUsage(
                preferredLanguage: Locale.preferredLanguages.first,
                regionCode: Locale.current.regionCode
            )
        )
    }

    static func systemLanguage(
        languageCode: String,
        preferredLanguageCode: String?,
        prefersTraditionalScript: Bool,
        prefersHongKongOrMacauUsage: Bool = false
    ) -> FanBarLanguage {
        if languageCode == "ja" || preferredLanguageCode == "ja" { return .japanese }
        if languageCode == "ru" || preferredLanguageCode == "ru" { return .russian }
        if languageCode == "fr" || preferredLanguageCode == "fr" { return .french }
        if languageCode == "ko" || preferredLanguageCode == "ko" { return .korean }
        if languageCode == "de" || preferredLanguageCode == "de" { return .german }
        guard languageCode.hasPrefix("zh") else { return .english }
        guard prefersTraditionalScript else { return .chinese }
        // Most zh-Hant users are in Taiwan, and FanBar's Traditional copy used
        // Taiwan terms before the two were split, so only HK/MO opt out.
        return prefersHongKongOrMacauUsage ? .traditionalChinese : .traditionalChineseTaiwan
    }

    private static var preferredLanguageCode: String? {
        Locale.preferredLanguages.first?.lowercased().components(separatedBy: "-").first
    }

    /// FanBar ships no `.lproj` for the app itself, so `Locale.current` may
    /// carry only a region; the preferred-language list keeps the script
    /// (`zh-Hant-TW`) or at least the region (`zh-HK`) the user picked.
    private static var prefersTraditionalScript: Bool {
        if Locale.current.scriptCode == "Hant" { return true }
        let preferred = Locale.preferredLanguages.first?.lowercased() ?? ""
        guard preferred.hasPrefix("zh") else { return false }
        if preferred.contains("hant") { return true }
        if preferred.contains("hans") { return false }
        return ["-tw", "-hk", "-mo"].contains { preferred.hasSuffix($0) }
    }

    /// A region in the preferred language (`zh-Hant-HK`) wins over the
    /// system region, which only decides when the language names none.
    static func prefersHongKongOrMacauUsage(preferredLanguage: String?, regionCode: String?) -> Bool {
        let preferred = preferredLanguage?.lowercased() ?? ""
        if ["-hk", "-mo"].contains(where: { preferred.hasSuffix($0) }) { return true }
        guard !preferred.hasSuffix("-tw") else { return false }
        return ["HK", "MO"].contains(regionCode?.uppercased() ?? "")
    }

    /// Chinese readers get the Chinese originals of linked documents.
    public var isChinese: Bool {
        [.chinese, .traditionalChinese, .traditionalChineseTaiwan].contains(self)
    }

    public var isEnglish: Bool { self == .english }

    public var locale: Locale {
        let language = self == .system ? Self.current : self
        let identifier = language == .traditionalChineseTaiwan ? "zh-Hant-TW" : language.localizationIdentifier
        return Locale(identifier: identifier)
    }
}

/// Reads the current preference at lookup time. SwiftUI callers must also
/// observe `FanBarLanguage.preferenceKey` with AppStorage and read it in body;
/// a parent's redraw alone does not invalidate an unchanged child view.
@inline(__always)
public func fanBarText(_ chinese: String, _ english: String) -> String {
    localized(chinese, english, for: FanBarLanguage.current)
}

@inline(__always)
public func fanBarFormat(
    _ chinese: String,
    _ english: String,
    _ arguments: CVarArg...
) -> String {
    let template = localized(chinese, english, for: FanBarLanguage.current)
    return String(format: template, arguments: arguments)
}

private func localized(
    _ chinese: String,
    _ english: String,
    for language: FanBarLanguage
) -> String {
    switch language {
    case .english: english
    case .traditionalChinese: TraditionalChineseConverter.shared.convert(chinese, usage: .standard)
    case .traditionalChineseTaiwan: TraditionalChineseConverter.shared.convert(chinese, usage: .taiwan)
    // An entry missing from the catalog reads in English rather than as a key;
    // The catalog tests keep that from shipping.
    case .japanese: JapaneseCatalog.text(for: english) ?? english
    case .russian: RussianCatalog.text(for: english) ?? english
    case .french: FrenchCatalog.text(for: english) ?? english
    case .korean: KoreanCatalog.text(for: english) ?? english
    case .german: GermanCatalog.text(for: english) ?? english
    case .chinese, .system: chinese
    }
}

/// Which Traditional Chinese wording the converter produces.
enum TraditionalChineseUsage: Sendable {
    /// Character forms only, with corner-bracket quotes; no regional terms.
    case standard
    /// Taiwan terms, matching what macOS itself uses in zh-Hant-TW.
    case taiwan
}

/// Derives Traditional Chinese copy from the Simplified source strings so the
/// call sites keep a single Chinese literal. ICU's `Hans-Hant` transform only
/// maps characters; the Taiwan pass then swaps mainland terms for the ones
/// macOS itself uses in zh-Hant-TW (設定, 選單列, 登入項目, 記憶體…).
final class TraditionalChineseConverter: @unchecked Sendable {
    static let shared = TraditionalChineseConverter()

    private let lock = NSLock()
    private var cache: [String: String] = [:]

    /// Character slips in ICU's output, fixed for every Traditional variant
    /// before any vocabulary. ICU keeps 里 (village) for the locative 里, so
    /// it is fixed only behind the nouns FanBar puts it after, which keeps a
    /// future 公里 intact.
    private static let characterFixes: [(String, String)] = [
        ("欄里", "欄裡"),
        ("列里", "列裡"),
        ("單里", "單裡"),
        ("板里", "板裡"),
        ("”里", "”裡"),
        ("錄制", "錄製"),
        ("啓", "啟"),
    ]

    /// Shared by every Traditional variant, after the vocabulary.
    private static let punctuation: [(String, String)] = [
        ("“", "「"),
        ("”", "」"),
    ]

    /// Applied in order after the character transform, so longer phrases
    /// must precede the shorter terms they contain.
    private static let taiwanVocabulary: [(String, String)] = [
        // Variant forms some transforms emit; Taiwan's standard forms first,
        // so the phrase rules below only need to match one spelling.
        ("爲", "為"),
        ("裏", "裡"),
        ("纔", "才"),
        ("着", "著"),
        ("峯", "峰"),
        ("覈", "核"),
        ("登錄項與擴展", "登入項目與延伸功能"),
        ("登錄項", "登入項目"),
        ("登錄", "登入"),
        ("系統設置", "系統設定"),
        ("設置", "設定"),
        ("菜單欄", "選單列"),
        ("菜單", "選單"),
        ("在程序塢中", "在 Dock 中"),
        ("用於訪達、", "用於 Finder、"),
        ("程序", "程式"),
        // After 程序 → 程式, so 處理程序 is not turned into 處理程式.
        ("進程", "處理程序"),
        ("重啟", "重新啟動"),
        // 预设 (preset) also becomes 預設, so keep the default curve distinct.
        ("預設的默認", "預設的初始"),
        ("默認", "預設"),
        ("當前", "目前"),
        ("自定義", "自訂"),
        ("界面", "介面"),
        ("接口", "介面"),
        ("圖標", "圖像"),
        ("實時", "即時"),
        ("元數據", "中繼資料"),
        ("數據", "資料"),
        ("硬盤", "硬碟"),
        ("外接盤", "外接磁碟"),
        ("啟動盤", "啟動磁碟"),
        ("磁盤", "磁碟"),
        ("硬件", "硬體"),
        ("軟件", "軟體"),
        ("芯片", "晶片"),
        ("顯存", "顯示記憶體"),
        ("物理內存", "實體記憶體"),
        ("內存", "記憶體"),
        ("傳感器", "感測器"),
        ("屏幕", "螢幕"),
        ("倉庫", "儲存庫"),
        ("文件夾", "資料夾"),
        ("文件", "檔案"),
        ("用戶名", "使用者名稱"),
        ("用戶", "使用者"),
        ("序列號", "序號"),
        ("唯一標識", "唯一識別碼"),
        ("設備", "裝置"),
        ("信息", "資訊"),
        ("網絡", "網路"),
        ("聯網", "連網"),
        // Before 在線 → 線上, whose 上 would otherwise pair with a following
        // 報 (在線報告 → 線上報告 → 線回報告).
        ("上報", "回報"),
        ("在線", "線上"),
        ("社區", "社群"),
        ("鏈接", "連結"),
        ("緩存", "快取"),
        ("未上屏模塊", "未顯示模組"),
        ("已上屏", "已顯示"),
        ("模塊", "模組"),
        ("兼容", "相容"),
        ("添加", "加入"),
        ("內置", "內建"),
        ("外置", "外接"),
        ("創建", "建立"),
        ("導出", "匯出"),
        ("卸載", "解除安裝"),
        ("字節", "位元組"),
        ("字符", "字元"),
        ("文本", "文字"),
        ("採樣", "取樣"),
        ("命令行", "命令列"),
        ("粘貼", "貼上"),
        ("點擊", "按一下"),
        ("快捷鍵", "快速鍵"),
        ("彈窗", "彈出視窗"),
        ("日誌", "記錄"),
        ("郵件反饋", "以電子郵件回報"),
        ("反饋", "回報"),
        ("隱私", "隱私權"),
        ("本地", "本機"),
        ("獲取", "取得"),
        ("排查", "排除"),
        ("告警", "警示"),
        ("證書", "憑證"),
        ("脫敏", "去識別化"),
        ("物理配置", "實體配置"),
        ("卡死", "當機"),
        ("儘快", "盡快"),
        ("退出", "結束"),
        ("保存", "儲存"),
        ("運行", "執行"),
        ("支持", "支援"),
        ("撤銷", "還原"),
        ("返回了", "傳回了"),
        ("響應", "回應"),
        ("超時", "逾時"),
        ("檢測到", "偵測到"),
        ("拖動", "拖移"),
        ("智能", "智慧"),
        ("性能", "效能"),
        ("高級", "進階"),
        ("通用", "一般"),
        ("攝氏度", "攝氏"),
        ("華氏度", "華氏"),
    ]

    func convert(_ simplified: String, usage: TraditionalChineseUsage) -> String {
        // Both Traditional variants use Activity Monitor's name for the Wired legend.
        if simplified == "联动" { return "系統核心" }
        let key = "\(usage)\u{0}\(simplified)"
        lock.lock()
        defer { lock.unlock() }
        if let cached = cache[key] { return cached }

        var result = simplified.applyingTransform(
            StringTransform("Hans-Hant"),
            reverse: false
        ) ?? simplified
        let vocabulary = usage == .taiwan ? Self.taiwanVocabulary : []
        let rules = Self.characterFixes + vocabulary + Self.punctuation
        for (source, replacement) in rules {
            result = result.replacingOccurrences(of: source, with: replacement)
        }
        cache[key] = result
        return result
    }
}
