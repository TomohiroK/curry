import SwiftUI

enum KannyPalette {
    static let ink = Color(red: 0.05, green: 0.17, blue: 0.25)
    static let midnight = Color(red: 0.02, green: 0.07, blue: 0.12)
    static let navyPanel = Color(red: 0.03, green: 0.11, blue: 0.19)
    static let navyLift = Color(red: 0.06, green: 0.19, blue: 0.30)
    static let teal = Color(red: 0.05, green: 0.52, blue: 0.61)
    static let tealSoft = Color(red: 0.86, green: 0.96, blue: 0.95)
    static let coral = Color(red: 0.90, green: 0.30, blue: 0.24)
    static let coralSoft = Color(red: 1.00, green: 0.91, blue: 0.88)
    static let gold = Color(red: 0.94, green: 0.67, blue: 0.12)
    static let warmGold = Color(red: 1.00, green: 0.79, blue: 0.29)
    static let paper = Color(red: 1.00, green: 0.98, blue: 0.93)
    static let boardPaper = Color(red: 0.96, green: 0.93, blue: 0.86)
    static let wood = Color(red: 0.96, green: 0.84, blue: 0.65)
    static let line = Color(red: 0.13, green: 0.25, blue: 0.31).opacity(0.14)
}

enum KannyStrings {
    static let mission = L10n.string("game.mission", fallback: "ミッション")
    static let inspectPrompt = L10n.string("game.inspectPrompt", fallback: "コートを読んでから、カードを開こう")
    static let cardsReady = L10n.string("game.cardsReady", fallback: "5つの選択肢から、次の一手を選ぼう")
    static let shotClock = L10n.string("game.shotClock", fallback: "ショットクロック")
    static let paused = L10n.string("game.paused", fallback: "PAUSED")
    static let replay = L10n.string("game.replay", fallback: "前の動き")
    static let overlay = L10n.string("game.overlay", fallback: "オーバーレイ")
    static let menu = L10n.string("game.menu", fallback: "メニュー")
    static let close = L10n.string("common.close", fallback: "閉じる")
    static let continueGame = L10n.string("common.continue", fallback: "続ける")
    static let retry = L10n.string("common.retry", fallback: "もう一度")
    static let review = L10n.string("game.review", fallback: "振り返る")
    static let startPractice = L10n.string("lab.startPractice", fallback: "この戦術を練習する")
    static let noResults = L10n.string("common.noResults", fallback: "該当する項目はありません")
    static let detail = L10n.string("common.detail", fallback: "詳細")
    static let recent = L10n.string("glossary.recent", fallback: "最近見た")
    static let contentPacks = L10n.string("settings.contentPacks", fallback: "コンテンツパック")
    static let validation = L10n.string("content.validation", fallback: "検証")
}

struct KannySectionHeader: View {
    let eyebrow: String
    let title: String
    let subtitle: String?

    init(eyebrow: String, title: String, subtitle: String? = nil) {
        self.eyebrow = eyebrow
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(eyebrow.uppercased())
                .font(.system(size: 11, weight: .black, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(KannyPalette.teal)
            Text(title)
                .font(.system(size: 29, weight: .black, design: .rounded))
                .foregroundStyle(KannyPalette.ink)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(KannyPalette.ink.opacity(0.68))
            }
        }
    }
}

struct KannyPill: View {
    let title: String
    let color: Color

    init(_ title: String, color: Color = KannyPalette.teal) {
        self.title = title
        self.color = color
    }

    var body: some View {
        Text(title)
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .foregroundStyle(color)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(color.opacity(0.12), in: Capsule())
    }
}

struct KannyPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .black, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .frame(minHeight: 48)
            .background(KannyPalette.teal.opacity(configuration.isPressed ? 0.78 : 1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: KannyPalette.teal.opacity(0.22), radius: configuration.isPressed ? 2 : 7, y: configuration.isPressed ? 1 : 4)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct KannyCardSurface: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(KannyPalette.line, lineWidth: 1)
            }
            .shadow(color: KannyPalette.ink.opacity(0.08), radius: 13, y: 6)
    }
}

extension View {
    func kannyCardSurface() -> some View {
        modifier(KannyCardSurface())
    }
}
