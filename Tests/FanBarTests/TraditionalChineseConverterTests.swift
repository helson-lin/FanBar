import XCTest
@testable import FanBarShared

final class TraditionalChineseConverterTests: XCTestCase {
    private let converter = TraditionalChineseConverter.shared

    private func taiwan(_ simplified: String) -> String {
        converter.convert(simplified, usage: .taiwan)
    }

    func testUsesTaiwanTermsMacOSUses() {
        XCTAssertEqual(taiwan("打开系统设置"), "打開系統設定")
        XCTAssertEqual(taiwan("在“登录项与扩展”中允许 FanBar"), "在「登入項目與延伸功能」中允許 FanBar")
        XCTAssertEqual(taiwan("恢复默认曲线"), "恢復預設曲線")
        XCTAssertEqual(taiwan("选择状态在菜单栏里的样子。"), "選擇狀態在選單列裡的樣子。")
        XCTAssertEqual(taiwan("登录时启动 FanBar"), "登入時啟動 FanBar")
        XCTAssertEqual(taiwan("不会显示在程序坞中"), "不會顯示在 Dock 中")
        XCTAssertEqual(taiwan("恢复当前预设的默认曲线"), "恢復目前預設的初始曲線")
        XCTAssertEqual(taiwan("摄氏度 (°C)"), "攝氏 (°C)")
        XCTAssertEqual(taiwan("华氏度 (°F)"), "華氏 (°F)")
        XCTAssertEqual(
            taiwan("“自动”跟随 macOS“系统设置 › 通用 › 语言与地区”中的温度设置。"),
            "「自動」跟隨 macOS「系統設定 › 一般 › 語言與地區」中的溫度設定。"
        )
    }

    func testMemoryLabelsUseActivityMonitorTerms() {
        XCTAssertEqual(taiwan("物理内存"), "實體記憶體")
        XCTAssertEqual(taiwan("联动"), "系統核心")
        XCTAssertEqual(converter.convert("联动", usage: .standard), "系統核心")
    }

    func testUsesTaiwanTermsForHardwareAndPrivacyCopy() {
        XCTAssertEqual(taiwan("FanBar 内存压力偏高"), "FanBar 記憶體壓力偏高")
        XCTAssertEqual(taiwan("展开磁盘详情"), "展開磁碟詳情")
        XCTAssertEqual(taiwan("已添加全部模块"), "已加入全部模組")
        XCTAssertEqual(
            taiwan("不包含：序列号、用户名、文件路径、进程列表或系统日志。"),
            "不包含：序號、使用者名稱、檔案路徑、處理程序列表或系統記錄。"
        )
        XCTAssertEqual(taiwan("写入失败，请检查文件夹权限。"), "寫入失敗，請檢查資料夾權限。")
        XCTAssertEqual(taiwan("本机没有内置电池，无需检测电池温度。"), "本機沒有內建電池，無需檢測電池溫度。")
        XCTAssertEqual(taiwan("命令行工具"), "命令列工具")
        XCTAssertEqual(taiwan("之后可在设置的“通用”里更改。"), "之後可在設定的「一般」裡更改。")
        XCTAssertEqual(taiwan("录制快捷键"), "錄製快速鍵")
        XCTAssertEqual(taiwan("选择 FanBar 在菜单栏里的图标和显示内容。"), "選擇 FanBar 在選單列裡的圖像和顯示內容。")
        XCTAssertEqual(taiwan("在线报告及其社区统计贡献将被删除。"), "線上報告及其社群統計貢獻將被刪除。")
        XCTAssertEqual(taiwan("报告在线保留 90 天。"), "報告線上保留 90 天。")
        XCTAssertEqual(taiwan("上报记录与撤回"), "回報記錄與撤回")
        XCTAssertEqual(taiwan("传输所需的网络元数据。"), "傳輸所需的網路中繼資料。")
        XCTAssertEqual(taiwan("退出 FanBar"), "結束 FanBar")
        XCTAssertEqual(taiwan("检测在本机完成，不会自动上传设备信息。"), "檢測在本機完成，不會自動上傳裝置資訊。")
        XCTAssertEqual(taiwan("CPU 告警按平均温度判断；最高温度曲线用于观察瞬时峰值。"),
                       "CPU 警示按平均溫度判斷；最高溫度曲線用於觀察瞬時峰值。")
        XCTAssertEqual(taiwan("外接盘温度"), "外接磁碟溫度")
        XCTAssertEqual(taiwan("未上屏模块"), "未顯示模組")
        XCTAssertEqual(taiwan("全部模块均已上屏"), "全部模組均已顯示")
        XCTAssertEqual(taiwan("隐私与反馈"), "隱私權與回報")
    }

    func testTaiwanCopyHasNoMainlandTermsLeft() throws {
        let mainland = [
            "内存", "內存", "磁盤", "外接盤", "上屏", "模塊", "用戶", "文件", "進程", "網絡", "兼容", "添加", "設備",
            "信息", "軟件", "硬件", "芯片", "菜單", "設置", "默認", "支持", "在線", "緩存", "導出",
            "日誌", "上報", "獲取", "錄制", "元資料", "線回", "爲", "裏", "纔", "着", "峯", "啓",
        ]
        // Correct Taiwan wording that merely contains a mainland term:
        // 線上報告 (online report) holds 上報.
        let allowed = ["線上報"]
        let sites = try CatalogCallSites.scan()
        XCTAssertGreaterThan(sites.count, 200, "call-site scan found too little; check the pattern")
        for site in sites {
            let converted = taiwan(site.chinese)
            let checked = allowed.reduce(converted) { $0.replacingOccurrences(of: $1, with: "") }
            for term in mainland where checked.contains(term) {
                XCTFail("\"\(converted)\" still uses \(term) (\(site.location))")
            }
        }
    }

    func testStandardUsageOnlyConvertsCharacters() {
        let standard = converter.convert("打开系统设置", usage: .standard)
        XCTAssertEqual(standard, "打開系統設置")
        XCTAssertEqual(converter.convert("“自动”", usage: .standard), "「自動」")
    }

    func testEveryVariantFixesICUCharacterSlips() {
        let cases = [
            ("菜单里显示 %d / %d", "菜單裡顯示 %d / %d"),
            ("在菜单面板里为“%@”显示快捷按钮", "在菜單面板裡為「%@」顯示快捷按鈕"),
            ("选择 FanBar 在菜单栏里的图标和显示内容。", "選擇 FanBar 在菜單欄裡的圖標和顯示內容。"),
            ("面板开着时只在面板里显示。", "面板開著時只在面板裡顯示。"),
            ("样子跟随“菜单栏”里的设置。", "樣子跟隨「菜單欄」裡的設置。"),
            ("之后可在设置的“通用”里更改。", "之後可在設置的「通用」裡更改。"),
            ("取消录制快捷键", "取消錄製快捷鍵"),
            ("用于访达、启动台和菜单栏面板。", "用於訪達、啟動台和菜單欄面板。"),
        ]
        for (simplified, expected) in cases {
            XCTAssertEqual(converter.convert(simplified, usage: .standard), expected)
        }
    }

    func testStandardCopyHasNoICUCharacterSlipsLeft() throws {
        for site in try CatalogCallSites.scan() {
            let converted = converter.convert(site.chinese, usage: .standard)
            for slip in ["欄里", "列里", "單里", "板里", "」里", "錄制", "啓"] where converted.contains(slip) {
                XCTFail("\"\(converted)\" still has \(slip) (\(site.location))")
            }
        }
    }

    func testKeepsFormatSpecifiersIntact() {
        for usage in [TraditionalChineseUsage.standard, .taiwan] {
            XCTAssertEqual(
                converter.convert("另外 %d 个风扇，平均 %d RPM（%.0f%%）", usage: usage),
                "另外 %d 個風扇，平均 %d RPM（%.0f%%）"
            )
        }
    }

    func testLocalizationIdentifiers() {
        XCTAssertEqual(FanBarLanguage.english.localizationIdentifier, "en")
        XCTAssertEqual(FanBarLanguage.chinese.localizationIdentifier, "zh-Hans")
        XCTAssertEqual(FanBarLanguage.traditionalChinese.localizationIdentifier, "zh-Hant")
        XCTAssertEqual(FanBarLanguage.traditionalChineseTaiwan.localizationIdentifier, "zh-Hant")
        XCTAssertEqual(FanBarLanguage.traditionalChineseTaiwan.title, "繁體中文（台灣）")
        XCTAssertEqual(FanBarLanguage.traditionalChineseTaiwan.locale.identifier, "zh-Hant-TW")
        XCTAssertEqual(FanBarLanguage.traditionalChinese.locale.identifier, "zh-Hant")
    }

    func testEveryLanguageHasWidgetStrings() {
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("WidgetExtension/Resources")
        for language in FanBarLanguage.allCases where language != .system {
            let strings = resources.appendingPathComponent("\(language.localizationIdentifier).lproj/Localizable.strings")
            XCTAssertTrue(FileManager.default.fileExists(atPath: strings.path), "\(language): \(strings.path)")
        }
    }

    func testHongKongOrMacauUsageFollowsPreferredLanguageThenRegion() {
        let usage = FanBarLanguage.prefersHongKongOrMacauUsage
        XCTAssertTrue(usage("zh-Hant-HK", nil))
        XCTAssertTrue(usage("zh-HK", "TW"))
        XCTAssertTrue(usage("zh-Hant-MO", "US"))
        XCTAssertFalse(usage("zh-Hant-TW", "HK"), "the language's own region wins")
        XCTAssertFalse(usage("zh-TW", nil))
        XCTAssertTrue(usage("zh-Hant", "HK"))
        XCTAssertTrue(usage("zh-Hant", "mo"))
        XCTAssertFalse(usage("zh-Hant", "TW"))
        XCTAssertFalse(usage("zh-Hant", nil))
        XCTAssertFalse(usage(nil, nil))
    }

    func testSystemLanguagePicksTaiwanUnlessHongKongOrMacau() {
        XCTAssertEqual(FanBarLanguage.systemLanguage(
            languageCode: "zh", preferredLanguageCode: "zh", prefersTraditionalScript: true
        ), .traditionalChineseTaiwan)
        XCTAssertEqual(FanBarLanguage.systemLanguage(
            languageCode: "zh", preferredLanguageCode: "zh", prefersTraditionalScript: true,
            prefersHongKongOrMacauUsage: true
        ), .traditionalChinese)
        XCTAssertEqual(FanBarLanguage.systemLanguage(
            languageCode: "zh", preferredLanguageCode: "zh", prefersTraditionalScript: false,
            prefersHongKongOrMacauUsage: true
        ), .chinese)
    }

    func testFanBarTextUsesSelectedTraditionalVariant() {
        let defaults = UserDefaults.standard
        let saved = defaults.object(forKey: FanBarLanguage.preferenceKey)
        defer { defaults.set(saved, forKey: FanBarLanguage.preferenceKey) }

        defaults.set(FanBarLanguage.traditionalChineseTaiwan.rawValue, forKey: FanBarLanguage.preferenceKey)
        XCTAssertEqual(fanBarText("内存", "Memory"), "記憶體")
        defaults.set(FanBarLanguage.traditionalChinese.rawValue, forKey: FanBarLanguage.preferenceKey)
        XCTAssertEqual(fanBarText("内存", "Memory"), "內存")
    }
}
