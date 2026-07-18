import Foundation
import Observation

struct TacticalCardPresentation: Hashable, Identifiable {
    let cardID: TacticalCardID
    let displayNameJP: String
    let displayNameEN: String
    let executionDuration: TimeInterval
    let category: OffensiveCategory
    let revealedRank: Int?
    let revealedStars: Int?
    let isSelected: Bool

    var id: String { cardID.rawValue }
}

enum TacticalOutcomeTone: Hashable, Sendable {
    case positive
    case caution
    case negative
}

private enum TacticalPresentationTiming {
    static let cardRevealDelay: UInt64 = 260_000_000
    static let outcomeDwell: UInt64 = 850_000_000
}

struct TacticalOutcomeFeedback: Hashable, Sendable {
    let choiceLabel: String
    let choiceDetail: String
    let choiceTone: TacticalOutcomeTone
    let situationLabel: String
    let situationDetail: String
    let situationTone: TacticalOutcomeTone
    let symbolName: String

    init(evaluation: CardEvaluation) {
        // The defense can anticipate even the top-ranked card, so the decision and resulting court state stay independent.
        switch evaluation.contextualRank {
        case OutcomeRank.best:
            choiceLabel = "絶妙！"
            choiceDetail = "この局面で最も有効な選択です"
            choiceTone = .positive
        case OutcomeRank.good:
            choiceLabel = "良い選択"
            choiceDetail = "状況に合った選択ができています"
            choiceTone = .positive
        case OutcomeRank.caution:
            choiceLabel = "やや微妙"
            choiceDetail = "もっと守備を動かせる選択がありました"
            choiceTone = .caution
        default:
            choiceLabel = "微妙な選択"
            choiceDetail = "守備に読まれやすい選択でした"
            choiceTone = .negative
        }

        switch evaluation.result {
        case .cleanShot:
            situationLabel = "局面: 3Pチャンス！"
            situationDetail = "カニーがフリーになる形を作れました"
            situationTone = .positive
            symbolName = "sparkles"
        case .advantage:
            situationLabel = "局面: 好転"
            situationDetail = "守備の隙を突いて有利な局面になりました"
            situationTone = .positive
            symbolName = "arrow.up.right.circle.fill"
        case .continuation:
            situationLabel = "局面: 次のチャンスへ"
            situationDetail = "プレーをつないで次の読みへ進めます"
            situationTone = .positive
            symbolName = "arrow.right.circle.fill"
        case .reset:
            situationLabel = "局面: 停滞"
            situationDetail = "守備を動かせず、組み直しになりました"
            situationTone = .caution
            symbolName = "arrow.triangle.2.circlepath"
        case .worsenedSituation:
            situationLabel = "局面: 悪化"
            situationDetail = "守備に読まれ、選択肢が狭まりました"
            situationTone = .negative
            symbolName = "arrow.down.right.circle.fill"
        case .forcedShot:
            situationLabel = "局面: 苦しいシュート"
            situationDetail = "守備の圧力が強く、難しい形になりました"
            situationTone = .caution
            symbolName = "exclamationmark.triangle.fill"
        case .catchDenied, .passStolen, .turnover, .shotClockViolation:
            situationLabel = "局面: 失敗"
            situationDetail = "このプレーは守備に止められました"
            situationTone = .negative
            symbolName = "xmark.octagon.fill"
        }
    }

    private enum OutcomeRank {
        static let best = 1
        static let good = 2
        static let caution = 3
    }
}

@MainActor
@Observable
final class GameStore {
    @ObservationIgnored private var machine: GameStateMachine?
    @ObservationIgnored private var content: ScenarioContent?
    @ObservationIgnored private var clockTimer: Timer?
    @ObservationIgnored private var revealTask: Task<Void, Never>?
    @ObservationIgnored private var automaticCardRevealTask: Task<Void, Never>?

    private(set) var state: GameState?
    private(set) var currentCards: [TacticalCardDefinition] = []
    private(set) var currentSituation: SituationDefinition?
    private(set) var currentDefensePattern: DefensivePatternDefinition?
    private(set) var lastEvaluation: CardEvaluation?
    private(set) var errorMessage: String?
    private(set) var isAutomaticCardRevealPending = false
    private(set) var isNextActionPromptVisible = false
    var overlayOptions: TacticalOverlayOptions = .none
    var replayNonce = 0

    init(difficulty: Difficulty = .normal) {
        loadCoreScenario(difficulty: difficulty)
    }

    var phase: GamePhase { state?.phase ?? .situationPreview }
    var difficulty: Difficulty { state?.difficulty ?? .normal }
    var remainingClock: TimeInterval { state?.remainingClock ?? 0 }
    var isClockRunning: Bool { state?.isClockRunning ?? false }
    var possessionNumber: Int { state?.metadata.possessionNumber ?? 1 }
    var score: ScoreState { state?.metadata.score ?? .zero }
    var canOpenCards: Bool { phase == .situationPreview && machine != nil }
    var canSelectCards: Bool { phase == .decisionActive }
    var isReviewAvailable: Bool { phase == .possessionEnded }
    var situationTitle: String { currentSituation?.displayNameJP ?? L10n.string("game.loadingSituation", fallback: "局面を準備中") }
    var defenseTitle: String { currentDefensePattern?.displayNameJP ?? L10n.string("game.loadingDefense", fallback: "守備を準備中") }

    var phasePrompt: String {
        switch phase {
        case .situationPreview:
            KannyStrings.inspectPrompt
        case .revealingCards:
            L10n.string("game.revealing", fallback: "カードを公開中…")
        case .decisionActive:
            KannyStrings.cardsReady
        case .actionResolving:
            L10n.string("game.resolving", fallback: "オフェンスと守備が動いています")
        case .situationSettling:
            L10n.string("game.settling", fallback: "次の局面へ整えています")
        case .possessionEnded:
            L10n.string("game.ended", fallback: "ポゼッション終了")
        case .review:
            L10n.string("game.reviewing", fallback: "振り返り中")
        }
    }

    var visibleCards: [TacticalCardPresentation] {
        currentCards.map { card in
            let isSelected = state?.selectedCardID == card.id
            let evaluation = isSelected ? lastEvaluation : nil
            return TacticalCardPresentation(
                cardID: card.id,
                displayNameJP: card.displayNameJP,
                displayNameEN: card.displayNameEN,
                executionDuration: card.baseExecutionDuration,
                category: card.category,
                revealedRank: evaluation?.contextualRank,
                revealedStars: evaluation?.stars,
                isSelected: isSelected
            )
        }
    }

    var latestOutcomeFeedback: TacticalOutcomeFeedback? {
        guard let lastEvaluation else { return nil }
        switch phase {
        case .actionResolving, .situationSettling, .situationPreview:
            return TacticalOutcomeFeedback(evaluation: lastEvaluation)
        case .revealingCards, .decisionActive, .possessionEnded, .review:
            return nil
        }
    }

    var outcomeHeroFeedback: TacticalOutcomeFeedback? {
        guard phase == .actionResolving || isAutomaticCardRevealPending else { return nil }
        return latestOutcomeFeedback
    }

    var availableCardCount: Int {
        content?.cards.count ?? currentCards.count
    }

    var recentActionNames: [String] {
        guard let state else { return [] }
        return state.actionHistory.suffix(3).compactMap { action in
            cardName(for: action.selectedCardID)
        }
    }

    var encounteredGlossaryIDs: Set<String> {
        guard let state else { return [] }
        return Set(state.actionHistory.compactMap { action in
            cardDefinition(for: action.selectedCardID)?.glossaryEntryID.rawValue
        })
    }

    var glossaryConcepts: [LearningConcept] {
        guard let content, !content.glossaryEntries.isEmpty else {
            return LearningCatalog.glossary
        }
        return content.glossaryEntries.map { entry in
            let enrichment = LearningCatalog.glossary.first { $0.japaneseName == entry.displayNameJP }
            return LearningConcept.gameplayBacked(entry: entry, enrichment: enrichment)
        }
    }

    var offenseLabConcepts: [LearningConcept] {
        guard let content else { return LearningCatalog.offense }
        let cardGlossaryIDs = Set(content.cards.map(\.glossaryEntryID.rawValue))
        let concepts = glossaryConcepts.filter { cardGlossaryIDs.contains($0.id) }
        return concepts.isEmpty ? LearningCatalog.offense : concepts
    }

    var defenseLabConcepts: [LearningConcept] {
        guard let content else { return LearningCatalog.defense }
        let patternGlossaryIDs = Set(content.defensivePatterns.map(\.glossaryEntryID.rawValue))
        let concepts = glossaryConcepts.filter { patternGlossaryIDs.contains($0.id) }
        return concepts.isEmpty ? LearningCatalog.defense : concepts
    }

    var reviewDecisions: [ReviewDecisionPresentation] {
        guard let state else { return [] }
        return state.reviewRecords.map { record in
            let selectedCard = cardDefinition(for: record.selectedCardID)
            let predictionCard = cardDefinition(for: record.defensePrediction.predictedActionID)
            let defense = defenseDefinition(for: record.defensivePatternID)
            let facts = record.evaluation.explanationFactIDs.compactMap { factText(for: $0) }
            let resultSummary = resultDescription(record.evaluation.result)

            return ReviewDecisionPresentation(
                id: record.id,
                situationTitle: situationDefinition(for: record.snapshot.situationID)?.displayNameJP ?? L10n.string("review.situation", fallback: "局面"),
                selectedCardName: selectedCard?.displayNameJP ?? L10n.string("review.unknownCard", fallback: "選択したカード"),
                selectedCardEnglishName: selectedCard?.displayNameEN ?? "",
                contextualRank: record.evaluation.contextualRank,
                stars: record.evaluation.stars,
                predictedCardName: predictionCard?.displayNameJP ?? L10n.string("review.unknownPrediction", fallback: "予測された動き"),
                defensePatternName: defense?.displayNameJP ?? L10n.string("review.unknownDefense", fallback: "守備パターン"),
                positionExplanation: facts.first ?? L10n.string("review.positionFallback", fallback: "この局面の位置と動きの相性を確認します。"),
                defenseExplanation: facts.dropFirst().first ?? L10n.string("review.defenseFallback", fallback: "守備は予測したルートを優先して守りました。"),
                courtChangeSummary: resultSummary,
                betterAlternativeName: record.betterAlternativeCardID.flatMap(cardName(for:)),
                startingClock: record.clockBreakdown.startingClock,
                decisionElapsed: record.clockBreakdown.decisionElapsed,
                actionDuration: record.clockBreakdown.actionDuration,
                remainingClock: record.clockBreakdown.remainingClock
            )
        }
    }

    var reviewOutcomeTitle: String {
        guard let terminalResult = state?.terminalResult else {
            return L10n.string("review.outcome", fallback: "ポゼッションの結果")
        }
        return resultDescription(terminalResult)
    }

    var reviewOutcomeDetail: String {
        guard let lastReview = reviewDecisions.last else {
            return L10n.string("review.outcomeDetail", fallback: "選択の因果関係を確認しましょう。")
        }
        return lastReview.defenseExplanation
    }

    var courtState: CourtSceneState {
        guard let situation = currentSituation,
              let content,
              let formation = content.formation(withID: situation.formationID) else {
            return .preview
        }

        let offense = formation.players.map { player in
            CourtPlayerPresentation(
                id: player.id,
                displayName: roleShortName(player.role),
                roleLabel: roleLabel(player.role),
                position: courtPoint(for: player.spot),
                team: .offense,
                facing: courtFacing(player.facing),
                isKanny: player.role == .kanny,
                isBallHandler: player.role == situation.ballHandlerRole
            )
        }

        let defenseAssignments = currentDefensePattern?.assignments ?? []
        let defense = defenseAssignments.isEmpty
            ? fallbackDefenders(for: situation)
            : defenseAssignments.map { assignment in
                CourtPlayerPresentation(
                    id: assignment.id,
                    displayName: "D",
                    roleLabel: defensiveRoleLabel(assignment),
                    // Rendering offsets keep close matchups readable without
                    // changing the finite tactical spot used by evaluation.
                    position: defenderCourtPoint(for: assignment),
                    team: .defense,
                    facing: courtFacing(assignment.facing),
                    isKanny: false,
                    isBallHandler: false
                )
            }

        let ballOwner = formation.players.first(where: { $0.role == situation.ballHandlerRole })
        let ballPoint: NormalizedCourtPoint
        if let ballOwner {
            let ownerPoint = courtPoint(for: ballOwner.spot)
            ballPoint = NormalizedCourtPoint(x: ownerPoint.x + 0.018, y: ownerPoint.y + 0.014)
        } else {
            ballPoint = .init(x: 0.5, y: 0.3)
        }

        return CourtSceneState(
            players: offense + defense,
            ball: CourtBallPresentation(
                position: ballPoint,
                state: ballState,
                ownerID: ballOwner?.id
            ),
            movementPaths: movementPaths(for: situation),
            overlayOptions: overlayOptions,
            actionLabel: phase == .actionResolving || replayNonce > 0 ? selectedCardName ?? recentActionNames.last : nil
        )
    }

    func openCards() {
        guard var machine else { return }
        do {
            automaticCardRevealTask?.cancel()
            isAutomaticCardRevealPending = false
            dismissNextActionPrompt()
            try machine.beginCardReveal()
            self.machine = machine
            synchronize()
            revealTask?.cancel()
            revealTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: TacticalPresentationTiming.cardRevealDelay)
                guard !Task.isCancelled else { return }
                self?.activateCards()
            }
        } catch {
            handle(error)
        }
    }

    func selectCard(_ card: TacticalCardPresentation) {
        guard var machine else { return }
        do {
            dismissNextActionPrompt()
            let evaluation = try machine.selectCard(card.cardID, at: ProcessInfo.processInfo.systemUptime)
            lastEvaluation = evaluation
            self.machine = machine
            synchronize()
        } catch {
            handle(error)
        }
    }

    func enterReview() {
        guard var machine else { return }
        do {
            try machine.enterReview()
            self.machine = machine
            synchronize()
        } catch {
            handle(error)
        }
    }

    func reset() {
        guard var machine else { return }
        do {
            revealTask?.cancel()
            cancelAutomaticAdvance()
            try machine.reset()
            lastEvaluation = nil
            replayNonce = 0
            self.machine = machine
            synchronize()
        } catch {
            handle(error)
        }
    }

    func restart(with difficulty: Difficulty) {
        loadCoreScenario(difficulty: difficulty)
    }

    func cancelAutomaticAdvance() {
        revealTask?.cancel()
        revealTask = nil
        automaticCardRevealTask?.cancel()
        automaticCardRevealTask = nil
        isAutomaticCardRevealPending = false
        dismissNextActionPrompt()
    }

    func toggleOverlay(_ keyPath: WritableKeyPath<TacticalOverlayOptions, Bool>) {
        overlayOptions[keyPath: keyPath].toggle()
    }

    func setOverlay(_ keyPath: WritableKeyPath<TacticalOverlayOptions, Bool>, enabled: Bool) {
        overlayOptions[keyPath: keyPath] = enabled
    }

    func replayLastAction() {
        guard !recentActionNames.isEmpty else { return }
        replayNonce += 1
    }

    func dismissError() {
        errorMessage = nil
    }

    func stopClockUpdates() {
        clockTimer?.invalidate()
        clockTimer = nil
    }

    private var selectedCardName: String? {
        guard let cardID = state?.selectedCardID else { return nil }
        return cardName(for: cardID)
    }

    private var ballState: CourtBallState {
        switch phase {
        case .actionResolving:
            return .passing
        case .decisionActive:
            return .dribbling
        case .situationPreview, .revealingCards, .situationSettling, .possessionEnded, .review:
            return .attached
        }
    }

    private func loadCoreScenario(difficulty: Difficulty) {
        stopClockUpdates()
        revealTask?.cancel()
        cancelAutomaticAdvance()
        do {
            let loadedContent = try ContentLoader().loadBundledCore()
            let machine = try GameStateMachine(content: loadedContent, difficulty: difficulty)
            content = loadedContent
            self.machine = machine
            lastEvaluation = nil
            replayNonce = 0
            errorMessage = nil
            synchronize()
        } catch {
            content = nil
            machine = nil
            state = nil
            currentCards = []
            currentSituation = nil
            currentDefensePattern = nil
            handle(error)
        }
    }

    private func activateCards() {
        guard var machine else { return }
        do {
            try machine.activateCards(at: ProcessInfo.processInfo.systemUptime)
            self.machine = machine
            synchronize()
            if !recentActionNames.isEmpty {
                presentNextActionPrompt()
            }
        } catch {
            handle(error)
        }
    }

    private func advanceClock() {
        guard var machine else {
            stopClockUpdates()
            return
        }
        machine.advance(to: ProcessInfo.processInfo.systemUptime)
        self.machine = machine
        synchronize()
    }

    private func synchronize() {
        guard let machine else { return }
        let previousPhase = state?.phase
        state = machine.state
        currentCards = machine.currentCards
        currentSituation = machine.currentSituation
        currentDefensePattern = machine.currentDefensePattern
        if let evaluation = machine.state.pendingResolution?.evaluation {
            lastEvaluation = evaluation
        }
        if previousPhase == .actionResolving, phase == .situationPreview {
            scheduleAutomaticCardReveal()
        }
        updateClockTimerIfNeeded()
    }

    private func scheduleAutomaticCardReveal() {
        guard phase == .situationPreview, !isAutomaticCardRevealPending else { return }
        automaticCardRevealTask?.cancel()
        isAutomaticCardRevealPending = true
        automaticCardRevealTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: TacticalPresentationTiming.outcomeDwell)
            guard let self,
                  !Task.isCancelled,
                  self.phase == .situationPreview,
                  self.isAutomaticCardRevealPending else {
                return
            }
            self.isAutomaticCardRevealPending = false
            self.openCards()
        }
    }

    private func presentNextActionPrompt() {
        isNextActionPromptVisible = true
    }

    private func dismissNextActionPrompt() {
        isNextActionPromptVisible = false
    }

    private func updateClockTimerIfNeeded() {
        guard isClockRunning else {
            stopClockUpdates()
            return
        }
        guard clockTimer == nil else { return }
        clockTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.advanceClock()
            }
        }
    }

    private func cardDefinition(for id: TacticalCardID) -> TacticalCardDefinition? {
        content?.card(withID: id)
    }

    private func cardName(for id: TacticalCardID) -> String? {
        cardDefinition(for: id)?.displayNameJP
    }

    private func defenseDefinition(for id: DefensivePatternID) -> DefensivePatternDefinition? {
        content?.defensivePattern(withID: id)
    }

    private func situationDefinition(for id: SituationID) -> SituationDefinition? {
        content?.situation(withID: id)
    }

    private func factText(for id: ExplanationFactID) -> String? {
        content?.explanationFact(withID: id)?.textJP
    }

    private func resultDescription(_ result: TacticalResult) -> String {
        switch result {
        case let .cleanShot(type, quality):
            L10n.string("review.result.cleanShot", fallback: "Kannyに\(shotName(type))の\(shotQualityName(quality))が生まれた")
        case let .forcedShot(type, quality):
            L10n.string("review.result.forcedShot", fallback: "Kannyは\(shotName(type))を\(shotQualityName(quality))で打たされた")
        case let .advantage(level, _):
            L10n.string("review.result.advantage", fallback: "\(advantageName(level))なアドバンテージを作り、次の局面へ進んだ")
        case .continuation:
            L10n.string("review.result.continuation", fallback: "Kannyの受け口をつなぐ次の局面へ進んだ")
        case .worsenedSituation:
            L10n.string("review.result.worsened", fallback: "守備がより厳しいパターンへ切り替わった")
        case .reset:
            L10n.string("review.result.reset", fallback: "配置を整え直して次の局面へ進んだ")
        case .catchDenied:
            L10n.string("review.result.catchDenied", fallback: "Kannyへのキャッチが消された")
        case .passStolen:
            L10n.string("review.result.passStolen", fallback: "パスコースを読まれて奪われた")
        case .turnover:
            L10n.string("review.result.turnover", fallback: "戦術的な不適合でポゼッションを失った")
        case .shotClockViolation:
            L10n.string("review.result.shotClock", fallback: "ショットクロックが切れた")
        }
    }

    private func shotName(_ type: ShotType) -> String {
        switch type {
        case .threePoint: L10n.string("shot.three", fallback: "3ポイント")
        case .midRange: L10n.string("shot.midRange", fallback: "ミドル")
        case .floater: L10n.string("shot.floater", fallback: "フローター")
        case .layup: L10n.string("shot.layup", fallback: "レイアップ")
        }
    }

    private func shotQualityName(_ quality: ShotQuality) -> String {
        switch quality {
        case .wideOpen: L10n.string("shotQuality.wideOpen", fallback: "完全にオープン")
        case .open: L10n.string("shotQuality.open", fallback: "オープン")
        case .lightlyContested: L10n.string("shotQuality.light", fallback: "軽いコンテスト")
        case .heavilyContested: L10n.string("shotQuality.heavy", fallback: "強いコンテスト")
        }
    }

    private func advantageName(_ level: AdvantageLevel) -> String {
        switch level {
        case .slight: L10n.string("advantage.slight", fallback: "小さな")
        case .clear: L10n.string("advantage.clear", fallback: "明確な")
        case .decisive: L10n.string("advantage.decisive", fallback: "決定的な")
        }
    }

    private func movementPaths(for situation: SituationDefinition) -> [CourtMovementPathPresentation] {
        let cardID: TacticalCardID?
        if phase == .actionResolving {
            cardID = state?.selectedCardID
        } else if replayNonce > 0 {
            cardID = state?.actionHistory.last?.selectedCardID
        } else {
            cardID = nil
        }
        guard let cardID, let card = cardDefinition(for: cardID) else {
            return []
        }
        let start = courtPoint(for: situation.kannySpot)
        let end: NormalizedCourtPoint
        switch card.category {
        case .backdoor, .straightCut, .curl:
            end = .init(x: 0.50, y: 0.68)
        case .flare, .relocate, .ghostScreen:
            end = .init(x: situation.kannySpot == .leftWing ? 0.74 : 0.26, y: 0.54)
        case .pinDown, .reScreen, .screenFlip:
            end = .init(x: situation.kannySpot == .leftCorner ? 0.35 : 0.65, y: 0.56)
        case .slip, .dribbleHandOff, .ballScreen, .hold:
            end = .init(x: 0.52, y: 0.51)
        }
        return [CourtMovementPathPresentation(
            id: "selected-path-\(card.id.rawValue)-\(replayNonce)",
            points: [start, end],
            label: card.displayNameJP
        )]
    }

    private func courtPoint(for spot: TacticalSpot) -> NormalizedCourtPoint {
        switch spot {
        case .top: .init(x: 0.50, y: 0.20)
        case .leftSlot: .init(x: 0.34, y: 0.34)
        case .rightSlot: .init(x: 0.66, y: 0.34)
        case .leftWing: .init(x: 0.20, y: 0.48)
        case .rightWing: .init(x: 0.80, y: 0.48)
        case .leftCorner: .init(x: 0.13, y: 0.12)
        case .rightCorner: .init(x: 0.87, y: 0.12)
        case .leftBlock: .init(x: 0.38, y: 0.69)
        case .rightBlock: .init(x: 0.62, y: 0.69)
        case .leftDunker: .init(x: 0.42, y: 0.77)
        case .rightDunker: .init(x: 0.58, y: 0.77)
        case .nail: .init(x: 0.50, y: 0.56)
        case .rim: .init(x: 0.50, y: 0.85)
        case .leftElbow: .init(x: 0.38, y: 0.57)
        case .rightElbow: .init(x: 0.62, y: 0.57)
        case .leftScreenPoint: .init(x: 0.37, y: 0.44)
        case .rightScreenPoint: .init(x: 0.63, y: 0.44)
        }
    }

    private func defenderCourtPoint(for assignment: DefenderAssignment) -> NormalizedCourtPoint {
        let base = courtPoint(for: assignment.spot)
        let offset: (x: CGFloat, y: CGFloat)

        if assignment.responsibilityTags.contains("ball") {
            offset = (CourtVisualSpacing.ballDefenderX, CourtVisualSpacing.ballDefenderY)
        } else if assignment.responsibilityTags.contains("top_lock")
                    || assignment.responsibilityTags.contains("face_guard")
                    || assignment.responsibilityTags.contains("deny") {
            offset = (CourtVisualSpacing.primaryMatchupX, CourtVisualSpacing.primaryMatchupY)
        } else if assignment.responsibilityTags.contains("low_man")
                    || assignment.responsibilityTags.contains("help")
                    || assignment.responsibilityTags.contains("loaded_help") {
            offset = (CourtVisualSpacing.helperX, CourtVisualSpacing.helperY)
        } else if assignment.responsibilityTags.contains("rim") {
            offset = (CourtVisualSpacing.rimX, CourtVisualSpacing.rimY)
        } else {
            offset = (CourtVisualSpacing.supportX, CourtVisualSpacing.supportY)
        }

        return NormalizedCourtPoint(x: base.x + offset.x, y: base.y + offset.y)
    }

    private func courtFacing(_ facing: FacingDirection) -> CourtFacingDirection {
        switch facing {
        case .left: .left
        case .right: .right
        case .towardBasket: .up
        case .awayFromBasket: .down
        }
    }

    private func fallbackDefenders(for situation: SituationDefinition) -> [CourtPlayerPresentation] {
        let kanny = courtPoint(for: situation.kannySpot)
        let ball = courtPoint(for: .top)
        let lockSide: CGFloat = kanny.x < 0.5 ? -0.045 : 0.045
        return [
            CourtPlayerPresentation(
                id: "fallback-top-lock",
                displayName: "D1",
                roleLabel: L10n.string("role.topLock", fallback: "トップロック"),
                position: .init(x: kanny.x + lockSide, y: kanny.y + 0.055),
                team: .defense,
                facing: kanny.x < 0.5 ? .lowerRight : .lowerLeft
            ),
            CourtPlayerPresentation(
                id: "fallback-on-ball",
                displayName: "D2",
                roleLabel: L10n.string("role.pointDefense", fallback: "オンボール"),
                position: .init(x: ball.x + 0.028, y: ball.y + 0.068),
                team: .defense,
                facing: .down
            ),
            CourtPlayerPresentation(
                id: "fallback-help",
                displayName: "D3",
                roleLabel: L10n.string("role.helper", fallback: "ヘルプ"),
                position: .init(x: 0.62, y: 0.61),
                team: .defense,
                facing: .lowerLeft
            ),
            CourtPlayerPresentation(
                id: "fallback-rim",
                displayName: "D4",
                roleLabel: L10n.string("role.rimProtector", fallback: "リム"),
                position: .init(x: 0.49, y: 0.76),
                team: .defense,
                facing: .down
            ),
            CourtPlayerPresentation(
                id: "fallback-corner",
                displayName: "D5",
                roleLabel: L10n.string("role.corner", fallback: "コーナー"),
                position: .init(x: kanny.x < 0.5 ? 0.83 : 0.17, y: 0.19),
                team: .defense,
                facing: .upperLeft
            )
        ]
    }

    private func roleShortName(_ role: PlayerRole) -> String {
        switch role {
        case .kanny: "KANNY"
        case .primaryBallHandler: "P1"
        case .wing: "P2"
        case .screener: "P3"
        case .big: "P4"
        case .pointOfAttackDefender, .helperDefender, .rimProtector: "D"
        }
    }

    private func roleLabel(_ role: PlayerRole) -> String {
        switch role {
        case .kanny: L10n.string("role.kanny", fallback: "シューター")
        case .primaryBallHandler: L10n.string("role.ballHandler", fallback: "ボール")
        case .wing: L10n.string("role.wing", fallback: "ウイング")
        case .screener: L10n.string("role.screener", fallback: "スクリーン")
        case .big: L10n.string("role.big", fallback: "ビッグ")
        case .pointOfAttackDefender: L10n.string("role.pointDefense", fallback: "オンボール")
        case .helperDefender: L10n.string("role.helper", fallback: "ヘルプ")
        case .rimProtector: L10n.string("role.rimProtector", fallback: "リム")
        }
    }

    private func defensiveRoleLabel(_ assignment: DefenderAssignment) -> String {
        if assignment.responsibilityTags.contains("top_lock") {
            return L10n.string("role.topLock", fallback: "トップロック")
        }
        return roleLabel(assignment.defenderRole)
    }

    private func handle(_ error: Error) {
        errorMessage = error.localizedDescription.isEmpty
            ? L10n.string("error.game", fallback: "ゲームの状態を更新できませんでした。")
            : error.localizedDescription
    }
}

private enum CourtVisualSpacing {
    static let ballDefenderX: CGFloat = 0
    static let ballDefenderY: CGFloat = -0.052
    static let primaryMatchupX: CGFloat = -0.042
    static let primaryMatchupY: CGFloat = 0.025
    static let helperX: CGFloat = -0.038
    static let helperY: CGFloat = 0.030
    static let rimX: CGFloat = 0.036
    static let rimY: CGFloat = -0.026
    static let supportX: CGFloat = 0.034
    static let supportY: CGFloat = -0.024
}
