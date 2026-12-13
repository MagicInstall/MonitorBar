//
//  Localization.swift
//  MonitorBar
//
//  跟随系统语言的六语言支持: 简体中文、繁體（香港）、繁體（台灣）、English、日本語、한국어。
//  系统语言不在支持列表时回退英语。页面直接调用 `L.t` / `L.f`。
//

import Foundation

/// 支持的语言, rawValue 与 `CFBundleLocalizations` 中的标识一致。
enum AppLanguage: String {
    case zhHans = "zh-Hans"
    case zhHantHK = "zh-Hant-HK"
    case zhHantTW = "zh-Hant-TW"
    case en
    case ja
    case ko

    /// 按系统偏好选择语言; 没有适配的语言回退英语。
    ///
    /// 取 `Locale.preferredLanguages` 中第一个支持的语言, 因此用户在
    /// 「系统设置 › 语言与地区 › 应用程序」里给 MonitorBar 单独指定的语言也会生效。
    static var systemPreferred: AppLanguage {
        for raw in Locale.preferredLanguages {
            let tag = raw.lowercased()
            if tag.hasPrefix("zh") {
                if tag.contains("-hk") || tag.contains("-mo") { return .zhHantHK }
                if tag.contains("hant") || tag.contains("-tw") { return .zhHantTW }
                return .zhHans
            }
            if tag.hasPrefix("ja") { return .ja }
            if tag.hasPrefix("ko") { return .ko }
            if tag.hasPrefix("en") { return .en }
        }
        return .en
    }

    var locale: Locale { Locale(identifier: rawValue) }
}

/// 一条文案的六种语言版本。
struct LocalizedText {
    let zh: String
    let hk: String
    let tw: String
    let en: String
    let ja: String
    let ko: String

    func value(for language: AppLanguage) -> String {
        switch language {
        case .zhHans: return zh
        case .zhHantHK: return hk
        case .zhHantTW: return tw
        case .en: return en
        case .ja: return ja
        case .ko: return ko
        }
    }
}

/// 全局取词入口。
///
/// 语言在启动时按系统偏好确定, 之后不再变化; 修改系统语言后重启 App 生效。
enum L {

    static let language = AppLanguage.systemPreferred

    static func t(_ key: String) -> String {
        Translations.table[key]?.value(for: language) ?? key
    }

    /// 带格式参数的文案; 占位符顺序由各语言自行决定。
    static func f(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: t(key), locale: language.locale, arguments: arguments)
    }
}
