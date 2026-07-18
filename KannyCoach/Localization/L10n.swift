import Foundation

enum L10n {
    static func string(_ key: String, fallback: String) -> String {
        NSLocalizedString(key, bundle: .main, value: fallback, comment: "")
    }

    static let appTitle = string("app.title", fallback: "KANNY COACH")
    static let play = string("tab.play", fallback: "プレイ")
    static let offenseLab = string("tab.offenseLab", fallback: "攻撃を学ぶ")
    static let defenseLab = string("tab.defenseLab", fallback: "守備を学ぶ")
    static let glossary = string("tab.glossary", fallback: "用語集")
    static let settings = string("tab.settings", fallback: "設定")
    static let openCards = string("game.openCards", fallback: "カードを開く")
}
