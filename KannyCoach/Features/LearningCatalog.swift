import Foundation

enum LearningConceptKind: String, CaseIterable, Hashable, Sendable {
    case offense
    case defense
    case screen
    case cut
    case help
    case rotation

    var displayNameJP: String {
        switch self {
        case .offense: L10n.string("glossary.filter.offense", fallback: "攻撃")
        case .defense: L10n.string("glossary.filter.defense", fallback: "守備")
        case .screen: L10n.string("glossary.filter.screen", fallback: "スクリーン")
        case .cut: L10n.string("glossary.filter.cut", fallback: "カット")
        case .help: L10n.string("glossary.filter.help", fallback: "ヘルプ")
        case .rotation: L10n.string("glossary.filter.rotation", fallback: "ローテーション")
        }
    }
}

struct LearningConcept: Hashable, Identifiable, Sendable {
    let id: String
    let japaneseName: String
    let englishName: String
    let kind: LearningConceptKind
    let shortDefinitionJP: String
    let detailedDefinitionJP: String
    let prerequisitesJP: String
    let objectiveJP: String
    let effectiveAgainstJP: String
    let poorMatchupsJP: String
    let followUpsJP: [String]
    let responsibilitiesJP: [String]
    let protectsJP: String
    let concedesJP: String
    let kanaGroup: String
}

/// The numbered Defense Lab follows the six reference templates, while the
/// glossary can still contain supporting rotations and outcome-specific variants.
/// Keeping the ID and preview formation together prevents the library artwork
/// from drifting away from the playable court diagram.
struct DefenseTemplateDescriptor: Hashable, Sendable, Identifiable {
    let conceptID: String
    let number: Int
    let previewFormationID: FormationID

    var id: String { conceptID }
}

enum DefenseTemplateCatalog {
    static let templates: [DefenseTemplateDescriptor] = [
        .init(conceptID: "basic_chase", number: 1, previewFormationID: "wide_pin_down"),
        .init(conceptID: "switch", number: 2, previewFormationID: "relocate_window"),
        .init(conceptID: "top_lock", number: 3, previewFormationID: "wide_pin_down"),
        .init(conceptID: "blitz", number: 4, previewFormationID: "backdoor_lane"),
        .init(conceptID: "ice", number: 5, previewFormationID: "backdoor_lane"),
        .init(conceptID: "weak_side", number: 6, previewFormationID: "relocate_window")
    ]

    static var conceptIDs: [String] {
        templates.map(\.conceptID)
    }

    static func descriptor(for conceptID: String) -> DefenseTemplateDescriptor? {
        templates.first(where: { $0.conceptID == conceptID })
    }
}

extension LearningConcept {
    /// Gameplay content remains authoritative; the catalog only enriches fields
    /// that the compact glossary schema does not yet carry.
    static func gameplayBacked(
        entry: GlossaryEntry,
        enrichment: LearningConcept? = nil
    ) -> LearningConcept {
        LearningConcept(
            id: entry.id.rawValue,
            japaneseName: entry.displayNameJP,
            englishName: entry.displayNameEN,
            kind: learningKind(for: entry.category),
            shortDefinitionJP: entry.shortDefinitionJP,
            detailedDefinitionJP: entry.detailedDefinitionJP,
            prerequisitesJP: enrichment?.prerequisitesJP ?? L10n.string("learning.runtime.prerequisites", fallback: "現在の局面で必要な役割と位置を確認します。"),
            objectiveJP: enrichment?.objectiveJP ?? L10n.string("learning.runtime.objective", fallback: "Kannyの受け口と次の判断を作ります。"),
            effectiveAgainstJP: enrichment?.effectiveAgainstJP ?? L10n.string("learning.runtime.effective", fallback: "戦術内容のタグと守備パターンの関係を確認します。"),
            poorMatchupsJP: enrichment?.poorMatchupsJP ?? L10n.string("learning.runtime.poor", fallback: "守備の責任と残り時間により、結果が変わります。"),
            followUpsJP: enrichment?.followUpsJP ?? [],
            responsibilitiesJP: enrichment?.responsibilitiesJP ?? [],
            protectsJP: enrichment?.protectsJP ?? L10n.string("learning.runtime.protects", fallback: "守備の保護対象は戦術コンテンツで定義されます。"),
            concedesJP: enrichment?.concedesJP ?? L10n.string("learning.runtime.concedes", fallback: "守備が譲るルートは戦術コンテンツで定義されます。"),
            kanaGroup: kanaGroup(for: entry.displayNameJP)
        )
    }

    private static func learningKind(for category: GlossaryCategory) -> LearningConceptKind {
        switch category {
        case .offense: return .offense
        case .defense: return .defense
        case .screen: return .screen
        case .cut: return .cut
        case .help: return .help
        case .rotation: return .rotation
        }
    }

    private static func kanaGroup(for title: String) -> String {
        guard let first = title.first else { return "ア" }
        switch first {
        case "ア", "イ", "ウ", "エ", "オ", "X": return "ア"
        case "カ", "キ", "ク", "ケ", "コ", "ゴ": return "カ"
        case "サ", "シ", "ス", "セ", "ソ", "ジ", "ズ": return "サ"
        case "タ", "チ", "ツ", "テ", "ト", "ダ", "デ", "ド": return "タ"
        case "ハ", "ヒ", "フ", "ヘ", "ホ", "バ", "ピ", "プ", "ペ", "ポ": return "ハ"
        case "ラ", "リ", "ル", "レ", "ロ": return "ラ"
        default: return "ア"
        }
    }
}

enum LearningCatalog {
    static var offense: [LearningConcept] {
        [
            concept(
                id: "pin-down", japanese: "ピンダウン", english: "Pin Down", kind: .offense,
                short: "味方の縦スクリーンを使い、Kannyをコーナーからウイングへ出す。",
                detail: "Kannyの進行方向にスクリーンを置き、チェイス役の追走角度をずらしてキャッチの窓を作る。",
                prerequisites: "コーナーまたはウイングにKanny、スクリーン役が1人必要。",
                objective: "追走守備の背後ではなく、スクリーンの横でキャッチする。",
                effective: "チェイス、遅れたヘルプ。",
                poor: "強いトップロック、事前スイッチ。",
                followUps: ["バックドア", "リロケート", "リスクリーン"],
                responsibilities: [], protects: "", concedes: "", kana: "ハ"
            ),
            concept(
                id: "flare", japanese: "フレア", english: "Flare", kind: .offense,
                short: "スクリーンから外側へ逃げ、パスの角度を広げる。",
                detail: "リング方向ではなく外へ開くことで、守備のスイッチやヘルプの重心を横に動かす。",
                prerequisites: "ボール保持者と外側へ開けるスペース。",
                objective: "ヘルプが届く前の外側キャッチ。",
                effective: "ペイントに重いヘルプ、ショー＆リカバー。",
                poor: "早いスイッチ、強いフェイスガード。",
                followUps: ["リロケート", "ゴーストスクリーン"],
                responsibilities: [], protects: "", concedes: "", kana: "ハ"
            ),
            concept(
                id: "backdoor", japanese: "バックドア", english: "Backdoor Cut", kind: .cut,
                short: "パスコースを切る守備の背中側へ切り込む。",
                detail: "トップロックや強いデナイで外側の受け口が閉じたとき、リング側の空いた裏を使う。",
                prerequisites: "守備者がKannyより外側を取っており、リングへの背後ルートがある。",
                objective: "守備の身体向きと責任の裏を取る。",
                effective: "トップロック、ボールデナイ。",
                poor: "ローマンヘルプが早い形、ペイントに人が多い形。",
                followUps: ["フローター", "リロケート"],
                responsibilities: [], protects: "", concedes: "", kana: "ハ"
            ),
            concept(
                id: "relocate", japanese: "リロケート", english: "Relocate", kind: .offense,
                short: "ボールの移動に合わせて、Kannyの受け口を作り直す。",
                detail: "最初のスクリーンで終わらず、ヘルプが動いた後に再びパス角度を作る継続アクション。",
                prerequisites: "味方のドライブまたはパス交換、空いたウイングかコーナー。",
                objective: "ヘルプの戻りより早く、次のキャッチを用意する。",
                effective: "ローテーション後、ヘルプが内側へ寄った形。",
                poor: "フェイスガード、デナイの継続。",
                followUps: ["キャッチ＆シュート", "リスクリーン"],
                responsibilities: [], protects: "", concedes: "", kana: "ラ"
            ),
            concept(
                id: "re-screen", japanese: "リスクリーン", english: "Re-screen", kind: .screen,
                short: "一度使われなかったスクリーンを反対角度でかけ直す。",
                detail: "守備が最初の角度に適応した後、スクリーンの向きと受け口を変えて追走ラインを再設定する。",
                prerequisites: "スクリーン役が再配置でき、残り時間に余裕がある。",
                objective: "同じ守備ルールに別の判断を迫る。",
                effective: "追走、ショー＆リカバー。",
                poor: "残り時間が少ない局面、プリスイッチ。",
                followUps: ["カール", "フレア"],
                responsibilities: [], protects: "", concedes: "", kana: "ラ"
            )
        ]
    }

    static var defense: [LearningConcept] {
        [
            concept(
                id: "basic_chase", japanese: "チェイス", english: "Chase", kind: .defense,
                short: "スクリーンを越えてKannyを追走し、最初のキャッチを遅らせる。",
                detail: "Kannyの担当がスクリーンを追い越し、ヘルプは一歩だけ寄ってロールとカットを確認する基本対応。",
                prerequisites: "追走役がスクリーンの進行方向を読み、ヘルプ役とリム役が縦のスペースを共有する。",
                objective: "スクリーン直後のフリーキャッチを与えない。",
                effective: "ピンダウン、連続するオフボールスクリーン。",
                poor: "バックドア、追走の背後へ出るリロケート。",
                followUps: ["バックドア", "リロケート"],
                responsibilities: ["担当はスクリーンを越えて追走", "ヘルプはカットを一歩だけタグ"], protects: "スクリーン直後の外側キャッチ", concedes: "追走の背後と二次的なリロケート", kana: "タ"
            ),
            concept(
                id: "switch", japanese: "スイッチ", english: "Switch", kind: .defense,
                short: "スクリーンに対して担当を交換し、追走の遅れをなくす。",
                detail: "誰がKannyを受け渡すかを明確にし、スクリーンの接触で生まれる遅れを消す守備。",
                prerequisites: "サイズ差を許容できる組み合わせと、早いコール。",
                objective: "スクリーンからの自由なキャッチを防ぐ。",
                effective: "ピンダウン、DHO、ボールスクリーン。",
                poor: "スリップ、ミスマッチのポスト利用。",
                followUps: ["スリップ", "Xアウト"],
                responsibilities: ["スクリーン前にコール", "新しい担当がボールとKannyを確認"], protects: "追走の遅れ", concedes: "サイズや位置のミスマッチ", kana: "サ"
            ),
            concept(
                id: "top_lock", japanese: "トップロック", english: "Top Lock", kind: .defense,
                short: "スクリーンの上側を先取りし、外側キャッチを消す。",
                detail: "Kannyがスクリーンを使って外へ出る前に進行線を切り、外側への受け口を狭くする。",
                prerequisites: "Kannyの動きとスクリーン位置を早く読めること。",
                objective: "スクリーン後の通常キャッチを与えない。",
                effective: "ピンダウン、単純なウイングへの上がり。",
                poor: "バックドア、強いローマンヘルプ不在。",
                followUps: ["バックドア警戒", "ローマンヘルプ"],
                responsibilities: ["追走役は外側を先取り", "ヘルプ役はリング方向を埋める"], protects: "外側のキャッチと即時シュート", concedes: "リング側の背後ルート", kana: "タ"
            ),
            concept(
                id: "blitz", japanese: "ブリッツ", english: "Blitz", kind: .defense,
                short: "ボールマンへ二人を当て、判断時間を奪う。",
                detail: "オンボール守備と近いヘルパーで一時的にトラップし、パスの起点を止める積極的な対応。",
                prerequisites: "二人目がボールマンへ届く距離にいて、残る3人のローテーション順が決まっていること。",
                objective: "ボールマンの前進と最初のパスを止める。",
                effective: "予測できるボールスクリーン、遅いゴーストアクション。",
                poor: "ショートロール、逆サイドへの早い展開。",
                followUps: ["ショートロール", "逆サイド展開"],
                responsibilities: ["一人目はボールを横へ追い込む", "二人目は中央への出口を閉じる"], protects: "ボールマンの即時判断", concedes: "ショートロールと遠いサイド", kana: "ハ"
            ),
            concept(
                id: "ice", japanese: "アイス", english: "Ice", kind: .defense,
                short: "サイドの攻撃を中央へ入れず、ベースライン側に限定する。",
                detail: "ボールマンをスクリーンの反対側へ誘導し、中央のドライブとスクリーン利用を同時に消す。",
                prerequisites: "オンボール守備が内側を閉じ、ビッグがベースライン側の侵入を待てること。",
                objective: "中央のペイント侵入を作らせない。",
                effective: "右・左スロットから始まるサイドアクション。",
                poor: "リジェクト、弱サイドへの素早いキックアウト。",
                followUps: ["リジェクト", "弱サイド3P"],
                responsibilities: ["オンボール役は中央を閉じる", "リム役はベースライン側を待つ"], protects: "中央のドライブとスクリーン利用", concedes: "リジェクトと弱サイドの外角", kana: "ア"
            ),
            concept(
                id: "weak_side", japanese: "ウィーク", english: "Weak", kind: .defense,
                short: "弱サイドを低い位置へ寄せ、リング周りを厚く守る。",
                detail: "ボールから遠い守備者を先にペイントへ寄せ、ロールとカットを複数人で塞ぐローテーション。",
                prerequisites: "ヘルプの優先順位と、遠い外角を誰が回収するかが明確であること。",
                objective: "リング周りの人数差を消す。",
                effective: "バックドア、ペイントへの連続カット。",
                poor: "弱サイドの追加パス、コーナー3P。",
                followUps: ["弱サイド3P", "追加パス"],
                responsibilities: ["低い位置の二人が最初のカットを止める", "最も遠い外角は遅れて回収"], protects: "リング周りのカットとロール", concedes: "弱サイドの外角と追加パス", kana: "ア"
            ),
            concept(
                id: "low-man-help", japanese: "ローマンヘルプ", english: "Low-man Help", kind: .help,
                short: "弱サイドの低い位置からリング周りを助ける。",
                detail: "ボールから遠い守備者が、カットやロールで生じるリング周りの空白を短時間だけ埋める。",
                prerequisites: "弱サイドの担当とローテーション順が明確であること。",
                objective: "バックドアとリングへの直線を止める。",
                effective: "バックドア、ロール、ペイント侵入。",
                poor: "逆サイドへの素早いキックアウト。",
                followUps: ["Xアウト", "リカバー"],
                responsibilities: ["リングへの最初のヘルプ", "外側への戻りを味方と共有"], protects: "リング周り", concedes: "弱サイド外角の一時的な空白", kana: "ラ"
            ),
            concept(
                id: "pre-switch", japanese: "プリスイッチ", english: "Pre-switch", kind: .rotation,
                short: "スクリーン前に担当を入れ替え、望まないマッチアップを避ける。",
                detail: "スクリーン接触後ではなく前に交換することで、守備が狙われる組み合わせを先に消す。",
                prerequisites: "スクリーンの予測と、近い守備者同士の連携。",
                objective: "Kannyの得意な対面を作らせない。",
                effective: "反復するオフボールスクリーン。",
                poor: "急なスリップ、逆方向へのカット。",
                followUps: ["スイッチ", "フェイスガード"],
                responsibilities: ["スクリーン前に担当を交換", "新しい追走役を確認"], protects: "狙われる守備者のマッチアップ", concedes: "一瞬の役割変更", kana: "ハ"
            ),
            concept(
                id: "x-out", japanese: "Xアウト", english: "X-out", kind: .rotation,
                short: "ヘルプ後に2人が交差して外側の担当を埋め直す。",
                detail: "低い位置のヘルプで空いた2人の外側担当を、斜めの交差ローテーションで回復する。",
                prerequisites: "ヘルプ役とウイング役の明確な優先順位。",
                objective: "リングを守りながら外角のキャッチも遅らせる。",
                effective: "ドライブからのキックアウト。",
                poor: "素早い追加パス、正確なリロケート。",
                followUps: ["クローズアウト", "リカバー"],
                responsibilities: ["最も危険な外側を先に取る", "残る担当を交差して回収"], protects: "ヘルプ後の外角", concedes: "追加パスへの一瞬の遅れ", kana: "ア"
            )
        ]
    }

    static var defenseTemplates: [LearningConcept] {
        let byID = Dictionary(uniqueKeysWithValues: defense.map { ($0.id, $0) })
        return DefenseTemplateCatalog.conceptIDs.compactMap { byID[$0] }
    }

    static var glossary: [LearningConcept] {
        offense + defense
    }

    private static func concept(
        id: String,
        japanese: String,
        english: String,
        kind: LearningConceptKind,
        short: String,
        detail: String,
        prerequisites: String,
        objective: String,
        effective: String,
        poor: String,
        followUps: [String],
        responsibilities: [String],
        protects: String,
        concedes: String,
        kana: String
    ) -> LearningConcept {
        func localized(_ field: String, _ fallback: String) -> String {
            L10n.string("learning.\(id).\(field)", fallback: fallback)
        }

        return LearningConcept(
            id: id,
            japaneseName: localized("name.jp", japanese),
            englishName: localized("name.en", english),
            kind: kind,
            shortDefinitionJP: localized("short", short),
            detailedDefinitionJP: localized("detail", detail),
            prerequisitesJP: localized("prerequisites", prerequisites),
            objectiveJP: localized("objective", objective),
            effectiveAgainstJP: localized("effective", effective),
            poorMatchupsJP: localized("poor", poor),
            followUpsJP: followUps.enumerated().map { index, item in localized("followup.\(index)", item) },
            responsibilitiesJP: responsibilities.enumerated().map { index, item in localized("responsibility.\(index)", item) },
            protectsJP: localized("protects", protects),
            concedesJP: localized("concedes", concedes),
            kanaGroup: kana
        )
    }
}
