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

private enum GameStoreError: LocalizedError {
    case missingDefenseStageStarts(Difficulty)

    var errorDescription: String? {
        switch self {
        case let .missingDefenseStageStarts(difficulty):
            "\(difficulty.rawValue) の開始守備パターンが登録されていません。"
        }
    }
}

struct TacticalOutcomeFeedback: Hashable, Sendable {
    let choiceLabel: String
    let choiceDetail: String
    let choiceTone: TacticalOutcomeTone
    let situationLabel: String
    let situationDetail: String
    let situationTone: TacticalOutcomeTone
    let symbolName: String
    let isShotClockViolation: Bool

    init(evaluation: CardEvaluation) {
        if case .shotClockViolation = evaluation.result {
            isShotClockViolation = true
        } else {
            isShotClockViolation = false
        }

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
        case .cleanShot(let shotType, _):
            situationLabel = shotType == .threePoint ? "局面: 3P成功！" : "局面: シュート成功！"
            situationDetail = shotType == .threePoint
                ? "カニーがフリーの3Pを決めました"
                : "カニーがフリーのシュートを決めました"
            situationTone = .positive
            symbolName = "sparkles"
        case .situationTransition(let state, _, _):
            switch state {
            case .improved:
                situationLabel = "局面: 好転"
                situationDetail = "守備の回収が遅れ、次の局面でも有利な配置を作れました"
                situationTone = .positive
                symbolName = "arrow.up.right.circle.fill"
            case .stalled:
                situationLabel = "局面: 停滞"
                situationDetail = "守備は整い直し、次の局面は五分の配置になりました"
                situationTone = .caution
                symbolName = "arrow.right.circle.fill"
            case .worsened:
                situationLabel = "局面: 悪化"
                situationDetail = "守備に先回りされ、次の局面では圧力が強まります"
                situationTone = .negative
                symbolName = "arrow.down.right.circle.fill"
            }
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
        case .catchDenied, .passStolen, .turnover:
            situationLabel = "局面: 失敗"
            situationDetail = "このプレーは守備に止められました"
            situationTone = .negative
            symbolName = "xmark.octagon.fill"
        case .shotClockViolation:
            situationLabel = "局面: 時間切れ"
            situationDetail = "ショットクロックが0.0秒になり、ポゼッションが終了しました"
            situationTone = .negative
            symbolName = "timer"
        }
    }

    static let shotClockExpired = TacticalOutcomeFeedback(
        choiceLabel: "時間切れ",
        choiceDetail: "残り時間内に戦術を完了できませんでした",
        choiceTone: .negative,
        situationLabel: "ショットクロック 0.0秒",
        situationDetail: "ショット前に残り時間が0.0秒になり、ポゼッションが終了しました",
        situationTone: .negative,
        symbolName: "timer",
        isShotClockViolation: true
    )

    private init(
        choiceLabel: String,
        choiceDetail: String,
        choiceTone: TacticalOutcomeTone,
        situationLabel: String,
        situationDetail: String,
        situationTone: TacticalOutcomeTone,
        symbolName: String,
        isShotClockViolation: Bool
    ) {
        self.choiceLabel = choiceLabel
        self.choiceDetail = choiceDetail
        self.choiceTone = choiceTone
        self.situationLabel = situationLabel
        self.situationDetail = situationDetail
        self.situationTone = situationTone
        self.symbolName = symbolName
        self.isShotClockViolation = isShotClockViolation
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
    @ObservationIgnored private var presentationTask: Task<Void, Never>?
    @ObservationIgnored private var presentationGeneration = 0
    @ObservationIgnored private let presentationTiming: TacticalPresentationTiming
    @ObservationIgnored private var outcomeCourtState: CourtSceneState?
    @ObservationIgnored private var outcomeSituationTitle: String?
    @ObservationIgnored private var outcomeDefenseTitle: String?
    @ObservationIgnored private var configuredDifficulty: Difficulty
    @ObservationIgnored private let defenseStageStartIndexPicker: (Int) -> Int

    private(set) var state: GameState?
    private(set) var currentCards: [TacticalCardDefinition] = []
    private(set) var currentSituation: SituationDefinition?
    private(set) var currentDefensePattern: DefensivePatternDefinition?
    private(set) var lastEvaluation: CardEvaluation?
    private(set) var errorMessage: String?
    private(set) var currentStageNumber = 1
    private(set) var presentationStage: TacticalPresentationStage = .idle
    private(set) var isNextActionPromptVisible = false
    var overlayOptions: TacticalOverlayOptions = .none
    var replayNonce = 0

    init(
        difficulty: Difficulty = .normal,
        presentationTiming: TacticalPresentationTiming = .live,
        defenseStageStartIndexPicker: @escaping (Int) -> Int = { upperBound in
            Int.random(in: 0..<upperBound)
        }
    ) {
        self.presentationTiming = presentationTiming
        self.defenseStageStartIndexPicker = defenseStageStartIndexPicker
        configuredDifficulty = difficulty
        loadCoreScenario(difficulty: difficulty)
    }

    var phase: GamePhase { state?.phase ?? .situationPreview }
    var difficulty: Difficulty { state?.difficulty ?? .normal }
    var remainingClock: TimeInterval { state?.remainingClock ?? 0 }
    var isClockRunning: Bool { state?.isClockRunning ?? false }
    var possessionNumber: Int { state?.metadata.possessionNumber ?? 1 }
    var score: ScoreState { state?.metadata.score ?? .zero }
    var canBeginSituationBriefing: Bool { phase == .situationPreview && machine != nil }
    var canSelectCards: Bool { phase == .decisionActive }
    var isReviewAvailable: Bool { phase == .possessionEnded }
    var isSituationBriefVisible: Bool { presentationStage == .situationBrief }
    var isOutcomePresentationVisible: Bool {
        presentationStage == .resolvingAction
            || presentationStage == .celebratingMadeThree
            || presentationStage == .showingOutcome
            || presentationStage == .awaitingNextSituation
    }
    var isMadeThreeCelebrationVisible: Bool {
        presentationStage == .celebratingMadeThree
    }
    var isNextSituationConfirmationVisible: Bool {
        presentationStage == .awaitingNextSituation
    }
    var isPresentationTransitionLocked: Bool {
        switch presentationStage {
        case .situationBrief, .revealingOptions, .resolvingAction, .celebratingMadeThree, .showingOutcome, .awaitingNextSituation:
            true
        case .idle, .choosingOption, .readyForReview:
            false
        }
    }
    var situationTitle: String { currentSituation?.displayNameJP ?? L10n.string("game.loadingSituation", fallback: "局面を準備中") }
    var defenseTitle: String { currentDefensePattern?.displayNameJP ?? L10n.string("game.loadingDefense", fallback: "守備を準備中") }
    var displayedSituationTitle: String {
        isOutcomePresentationVisible ? outcomeSituationTitle ?? situationTitle : situationTitle
    }
    var displayedDefenseTitle: String {
        isOutcomePresentationVisible ? outcomeDefenseTitle ?? defenseTitle : defenseTitle
    }

    var situationBrief: GameSituationBrief {
        let defenseDescription = currentDefensePattern
            .flatMap { content?.glossaryEntry(withID: $0.glossaryEntryID)?.detailedDefinitionJP }
            ?? currentDefensePattern?.meaningfulDifference
            ?? "守備の配置と向きを確認して、空いたルートを読みましょう。"
        let readPoint = currentSituation?.summaryFactIDs.compactMap(factText(for:)).first
            ?? "カニーとボールマンの位置を見て、守備が消しているルートを探しましょう。"
        let defenseTransition = latestDefenseTransition
        return GameSituationBrief(
            stageNumber: currentStageNumber,
            situationID: currentSituation?.id ?? "loading",
            formationID: currentSituation?.formationID ?? "loading",
            situationTitle: situationTitle,
            defenseTitle: defenseTitle,
            defenseDescription: defenseDescription,
            readPoint: readPoint,
            defenseTransition: defenseTransition
        )
    }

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
        if isShotClockExpired {
            return .shotClockExpired
        }
        guard let lastEvaluation else { return nil }
        switch phase {
        case .actionResolving, .situationSettling, .situationPreview, .possessionEnded:
            return TacticalOutcomeFeedback(evaluation: lastEvaluation)
        case .revealingCards, .decisionActive, .review:
            return nil
        }
    }

    var outcomeHeroFeedback: TacticalOutcomeFeedback? {
        guard isOutcomePresentationVisible,
              !isMadeThreeCelebrationVisible else {
            return nil
        }
        return latestOutcomeFeedback
    }

    var isShotClockExpired: Bool {
        guard let terminalResult = state?.terminalResult else { return false }
        if case .shotClockViolation = terminalResult {
            return true
        }
        return false
    }

    var reviewOutcomeClock: TimeInterval? {
        isShotClockExpired ? remainingClock : nil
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
        guard content != nil else { return LearningCatalog.defenseTemplates }
        let conceptsByID = Dictionary(uniqueKeysWithValues: glossaryConcepts.map { ($0.id, $0) })
        let templates = DefenseTemplateCatalog.conceptIDs.compactMap { conceptsByID[$0] }
        return templates.count == DefenseTemplateCatalog.templates.count
            ? templates
            : LearningCatalog.defenseTemplates
    }

    /// The Defense Lab draws from this exact content pack so its diagrams stay
    /// synchronized with the courts the player sees in a possession.
    var defenseLabContent: ScenarioContent? {
        content
    }

    var reviewDecisions: [ReviewDecisionPresentation] {
        guard let state else { return [] }
        return state.reviewRecords.map { record in
            let selectedCard = cardDefinition(for: record.selectedCardID)
            let predictionCard = cardDefinition(for: record.defensePrediction.predictedActionID)
            let defense = defenseDefinition(for: record.defensivePatternID)
            let facts = record.evaluation.explanationFactIDs.compactMap { factText(for: $0) }
            let resultSummary = reviewResultDescription(record.evaluation.result)
            let startCourtState = reviewStartCourtState(for: record.snapshot) ?? .empty
            let movementCourtState = reviewMovementCourtState(
                from: startCourtState,
                selectedCard: selectedCard
            )
            let resolvedCourtState = reviewResolvedCourtState(
                for: record,
                fallback: movementCourtState
            )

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
                remainingClock: record.clockBreakdown.remainingClock,
                endsPossession: record.evaluation.result.isTerminal,
                startCourtState: startCourtState,
                movementCourtState: movementCourtState,
                resolvedCourtState: resolvedCourtState,
                resultTitle: resultSummary,
                isMadeThree: isMadeThree(record.evaluation.result)
            )
        }
    }

    var reviewOutcomeTitle: String {
        guard let terminalResult = state?.terminalResult else {
            return L10n.string("review.outcome", fallback: "ポゼッションの結果")
        }
        return reviewResultDescription(terminalResult)
    }

    var reviewOutcomeDetail: String {
        if isShotClockExpired {
            return "画面のショットクロックが0.0秒になったため、ポゼッションが終了しました。"
        }
        guard let lastReview = reviewDecisions.last else {
            return L10n.string("review.outcomeDetail", fallback: "選択の因果関係を確認しましょう。")
        }
        return lastReview.defenseExplanation
    }

    var courtState: CourtSceneState {
        guard let situation = currentSituation,
              let content,
              let formation = content.formation(withID: situation.formationID),
              let pattern = currentDefensePattern,
              let players = CourtPresentationBuilder.players(
                formation: formation,
                pattern: pattern,
                ballHandlerRole: situation.ballHandlerRole
              ) else {
            return .empty
        }

        let ballOwner = formation.players.first(where: { $0.role == situation.ballHandlerRole })
        let ballHandlerPoint = ballOwner
            .map { CourtLayout.displayPoint(for: $0.spot) }
            ?? NormalizedCourtPoint(x: 0.5, y: 0.3)
        let ballPoint: NormalizedCourtPoint
        if ballOwner != nil {
            ballPoint = NormalizedCourtPoint(x: ballHandlerPoint.x + 0.018, y: ballHandlerPoint.y + 0.014)
        } else {
            ballPoint = .init(x: 0.5, y: 0.3)
        }

        return CourtSceneState(
            players: players,
            ball: CourtBallPresentation(
                position: ballPoint,
                state: ballState,
                ownerID: ballOwner?.id
            ),
            movementPaths: movementPaths(for: formation),
            overlayOptions: overlayOptions,
            actionLabel: phase == .actionResolving || replayNonce > 0 ? selectedCardName ?? recentActionNames.last : nil
        )
    }

    private func reviewStartCourtState(for snapshot: SituationSnapshot) -> CourtSceneState? {
        guard let content,
              let formation = content.formation(withID: snapshot.formationID),
              formation.players.first(where: { $0.role == .kanny })?.spot == snapshot.kannySpot else {
            return nil
        }
        return reviewCourtState(
            formationID: snapshot.formationID,
            defensePatternID: snapshot.defensivePatternID,
            ballHandlerRole: snapshot.ballHandlerRole,
            actionLabel: "開始配置"
        )
    }

    private func reviewResolvedCourtState(
        for record: ReviewRecord,
        fallback: CourtSceneState
    ) -> CourtSceneState {
        if !record.evaluation.result.isTerminal,
           let nextSituationID = record.evaluation.result.nextSituationID,
           let nextSituation = situationDefinition(for: nextSituationID),
           let nextPatternID = record.evaluation.result.nextDefensePatternID
                ?? nextSituation.defensivePatternID(for: difficulty),
           let nextCourt = reviewCourtState(
                formationID: nextSituation.formationID,
                defensePatternID: nextPatternID,
                ballHandlerRole: nextSituation.ballHandlerRole,
                actionLabel: reviewResultDescription(record.evaluation.result)
           ) {
            return nextCourt
        }

        let terminalBall: CourtBallPresentation
        if case .cleanShot = record.evaluation.result {
            terminalBall = CourtBallPresentation(
                position: CourtLayout.displayPoint(from: CourtLayout.basketTarget),
                state: .shooting
            )
        } else {
            terminalBall = CourtBallPresentation(
                position: fallback.ball.position,
                state: record.evaluation.result.isTerminal ? .loose : fallback.ball.state
            )
        }
        return CourtSceneState(
            players: fallback.players,
            ball: terminalBall,
            movementPaths: fallback.movementPaths,
            overlayOptions: fallback.overlayOptions,
            actionLabel: reviewResultDescription(record.evaluation.result),
            spotlightTarget: fallback.spotlightTarget,
            playerLabelMode: .identity,
            dimsNonSpotlightPlayers: false
        )
    }

    private func reviewCourtState(
        formationID: FormationID,
        defensePatternID: DefensivePatternID,
        ballHandlerRole: PlayerRole,
        actionLabel: String
    ) -> CourtSceneState? {
        guard let content,
              let formation = content.formation(withID: formationID),
              let pattern = content.defensivePattern(withID: defensePatternID),
              let players = CourtPresentationBuilder.players(
                formation: formation,
                pattern: pattern,
                ballHandlerRole: ballHandlerRole
              ) else {
            return nil
        }

        let ballOwner = formation.players.first(where: { $0.role == ballHandlerRole })
        let ownerPoint = ballOwner.map { CourtLayout.displayPoint(for: $0.spot) }
            ?? NormalizedCourtPoint(x: 0.5, y: 0.3)
        return CourtSceneState(
            players: players,
            ball: CourtBallPresentation(
                position: NormalizedCourtPoint(x: ownerPoint.x + 0.018, y: ownerPoint.y + 0.014),
                state: .dribbling,
                ownerID: ballOwner?.id
            ),
            actionLabel: actionLabel,
            playerLabelMode: .identity
        )
    }

    private func reviewMovementCourtState(
        from startCourtState: CourtSceneState,
        selectedCard: TacticalCardDefinition?
    ) -> CourtSceneState {
        guard let selectedCard,
              let kanny = startCourtState.players.first(where: \.isKanny),
              let path = reviewMovementPath(for: selectedCard, from: kanny.position),
              let destination = path.points.last else {
            return startCourtState
        }
        let moved = startCourtState.movingKanny(to: destination)
        return CourtSceneState(
            players: moved.players,
            ball: CourtBallPresentation(position: destination, state: .passing, ownerID: kanny.id),
            movementPaths: [path],
            overlayOptions: startCourtState.overlayOptions,
            actionLabel: selectedCard.displayNameJP,
            spotlightTarget: nil,
            playerLabelMode: .identity
        )
    }

    private func reviewMovementPath(
        for card: TacticalCardDefinition,
        from start: NormalizedCourtPoint
    ) -> CourtMovementPathPresentation? {
        let end: NormalizedCourtPoint
        switch card.category {
        case .backdoor, .straightCut, .curl:
            end = .init(x: 0.50, y: 0.62)
        case .flare, .relocate, .ghostScreen:
            end = .init(x: start.x < 0.5 ? 0.74 : 0.26, y: 0.54)
        case .pinDown, .reScreen, .screenFlip:
            end = .init(x: start.x < 0.5 ? 0.35 : 0.65, y: 0.56)
        case .slip, .dribbleHandOff, .ballScreen, .hold:
            end = .init(x: 0.52, y: 0.51)
        }
        return CourtMovementPathPresentation(
            id: "review-path-\(card.id.rawValue)",
            points: [start, end],
            label: card.displayNameJP
        )
    }

    private func isMadeThree(_ result: TacticalResult) -> Bool {
        if case .cleanShot(.threePoint, _) = result {
            return true
        }
        return false
    }

    var situationBriefCourtState: CourtSceneState {
        let court = courtState
        return CourtSceneState(
            players: court.players,
            ball: court.ball,
            movementPaths: [],
            overlayOptions: TacticalOverlayOptions(
                showsDefenderOrientation: true,
                showsPassingLanes: false,
                showsProtectedSpace: true,
                showsScreenLocations: true
            ),
            actionLabel: nil,
            spotlightTarget: .both,
            playerLabelMode: .identity,
            dimsNonSpotlightPlayers: false
        )
    }

    var presentedCourtState: CourtSceneState {
        isOutcomePresentationVisible ? outcomeCourtState ?? courtState : courtState
    }

    /// Starts the mandatory read of the next defensive situation before cards appear.
    func beginSituationBriefing() {
        guard machine != nil, phase == .situationPreview else { return }
        cancelScheduledPresentation()
        clearOutcomeSnapshot()
        presentationStage = .situationBrief
    }

    /// Advances only after the player explicitly confirms the full situation.
    func continueFromSituationBriefing() {
        guard presentationStage == .situationBrief else { return }
        cancelScheduledPresentation()
        openCards()
    }

    /// Keeps the result on screen until the player chooses to inspect the next situation.
    func continueToNextSituation() {
        guard presentationStage == .awaitingNextSituation,
              phase == .situationPreview else {
            return
        }
        guard let evaluation = lastEvaluation else {
            beginSituationBriefing()
            return
        }

        // Keep the outcome surface through the current touch event. Otherwise the
        // next situation's controls can receive the same touch when they appear.
        presentationStage = .showingOutcome
        schedulePresentation(after: presentationTiming.nextSituationDelay) { [weak self] in
            self?.presentNextSituationBrief(for: evaluation)
        }
    }

    private func presentNextSituationBrief(for evaluation: CardEvaluation) {
        guard var machine else {
            beginSituationBriefing()
            return
        }
        do {
            try machine.reconcileSituationPreview(with: evaluation)
            self.machine = machine
            synchronize()
        } catch {
            handle(error)
            return
        }
        beginSituationBriefing()
    }

    private func openCards() {
        guard var machine else { return }
        do {
            guard phase == .situationPreview else { return }
            presentationStage = .revealingOptions
            dismissNextActionPrompt()
            try machine.beginCardReveal()
            self.machine = machine
            synchronize()
            revealTask?.cancel()
            revealTask = Task { @MainActor [weak self] in
                guard let self else { return }
                try? await Task.sleep(nanoseconds: self.presentationTiming.cardRevealDelay)
                guard !Task.isCancelled else { return }
                self.activateCards()
            }
        } catch {
            handle(error)
        }
    }

    func selectCard(_ card: TacticalCardPresentation) {
        selectCard(card.cardID)
    }

    func selectCard(_ cardID: TacticalCardID) {
        guard var machine else { return }
        do {
            dismissNextActionPrompt()
            let evaluation = try machine.selectCard(cardID, at: ProcessInfo.processInfo.systemUptime)
            lastEvaluation = evaluation
            self.machine = machine
            presentationStage = .resolvingAction
            synchronize()
            captureOutcomeSnapshot()
        } catch {
            handle(error)
        }
    }

    func enterReview() {
        guard var machine else { return }
        do {
            try machine.enterReview()
            self.machine = machine
            presentationStage = .readyForReview
            synchronize()
        } catch {
            handle(error)
        }
    }

    /// Starts a new game stage from the difficulty-specific random start pool.
    func reset() {
        startNewGame()
    }

    /// Starts a clean possession without discarding a scenario that was already loaded successfully.
    /// Reloading bundled content during a Home -> Play transition can leave the UI empty if loading fails.
    func startNewGame() {
        guard machine != nil else {
            loadCoreScenario(difficulty: configuredDifficulty)
            return
        }
        startRandomDefenseStage(number: 1)
    }

    /// Continues from a completed possession into a separately randomized defense stage.
    func advanceToNextDefenseStage() {
        guard phase == .review || phase == .possessionEnded else { return }
        startRandomDefenseStage(number: currentStageNumber + 1)
    }

    func restart(with difficulty: Difficulty) {
        configuredDifficulty = difficulty
        loadCoreScenario(difficulty: difficulty)
    }

    func cancelPresentationFlow() {
        revealTask?.cancel()
        revealTask = nil
        cancelScheduledPresentation()
        presentationStage = .idle
        clearOutcomeSnapshot()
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
        cancelPresentationFlow()
        do {
            let loadedContent = try ContentLoader().loadBundledCore()
            let stageStart = try randomDefenseStageStart(in: loadedContent, difficulty: difficulty)
            let machine = try GameStateMachine(
                content: loadedContent,
                difficulty: difficulty,
                startingSituationID: stageStart.situationID,
                startingDefensePatternID: stageStart.defensivePatternID,
                startingShotClock: stageStart.startingShotClock
            )
            content = loadedContent
            self.machine = machine
            currentStageNumber = 1
            lastEvaluation = nil
            replayNonce = 0
            errorMessage = nil
            presentationStage = .idle
            clearOutcomeSnapshot()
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

    private func startRandomDefenseStage(
        number: Int
    ) {
        guard let content, var machine else {
            loadCoreScenario(difficulty: configuredDifficulty)
            return
        }

        do {
            let stageStart = try randomDefenseStageStart(
                in: content,
                difficulty: configuredDifficulty
            )
            stopClockUpdates()
            cancelPresentationFlow()
            try machine.reset(
                startingAt: stageStart.situationID,
                defensePatternID: stageStart.defensivePatternID,
                startingShotClock: stageStart.startingShotClock
            )
            self.machine = machine
            currentStageNumber = number
            lastEvaluation = nil
            replayNonce = 0
            errorMessage = nil
            synchronize()
        } catch {
            handle(error)
        }
    }

    private func randomDefenseStageStart(
        in content: ScenarioContent,
        difficulty: Difficulty
    ) throws -> DefenseStageStart {
        let registeredCandidates = content.defenseStageStarts(for: difficulty)
        guard !registeredCandidates.isEmpty else {
            throw GameStoreError.missingDefenseStageStarts(difficulty)
        }
        let proposedIndex = defenseStageStartIndexPicker(registeredCandidates.count)
        let index = min(max(0, proposedIndex), registeredCandidates.count - 1)
        return registeredCandidates[index]
    }

    private func activateCards() {
        guard var machine else { return }
        do {
            try machine.activateCards(at: ProcessInfo.processInfo.systemUptime)
            self.machine = machine
            synchronize()
            presentationStage = phase == .decisionActive ? .choosingOption : presentationStage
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
        if previousPhase == .actionResolving {
            switch phase {
            case .situationPreview:
                beginOutcomePresentation(continuesToNextSituation: true)
            case .possessionEnded:
                attachMadeThreeAnimationIfNeeded()
                beginOutcomePresentation(continuesToNextSituation: false)
            case .revealingCards, .decisionActive, .actionResolving, .situationSettling, .review:
                break
            }
        } else if phase == .possessionEnded {
            if isShotClockExpired {
                captureOutcomeSnapshot()
                beginOutcomePresentation(continuesToNextSituation: false)
            } else {
                presentationStage = .readyForReview
            }
        }
        updateClockTimerIfNeeded()
    }

    private func beginOutcomePresentation(continuesToNextSituation: Bool) {
        if !continuesToNextSituation, isMadeThreeTerminalResult {
            presentationStage = .celebratingMadeThree
            schedulePresentation(after: presentationTiming.madeThreeDwell) { [weak self] in
                guard let self, self.phase == .possessionEnded else { return }
                self.presentOutcomeHero(continuesToNextSituation: false)
            }
            return
        }

        presentOutcomeHero(continuesToNextSituation: continuesToNextSituation)
    }

    private func presentOutcomeHero(continuesToNextSituation: Bool) {
        presentationStage = .showingOutcome
        schedulePresentation(after: presentationTiming.outcomeDwell) { [weak self] in
            guard let self else { return }
            if continuesToNextSituation {
                guard self.phase == .situationPreview else { return }
                self.presentationStage = .awaitingNextSituation
            } else {
                guard self.phase == .possessionEnded else { return }
                self.presentationStage = .readyForReview
            }
        }
    }

    private func schedulePresentation(after nanoseconds: UInt64, action: @escaping @MainActor () -> Void) {
        cancelScheduledPresentation()
        let generation = presentationGeneration
        presentationTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: nanoseconds)
            guard let self,
                  !Task.isCancelled,
                  self.presentationGeneration == generation else {
                return
            }
            action()
        }
    }

    private func cancelScheduledPresentation() {
        presentationGeneration &+= 1
        presentationTask?.cancel()
        presentationTask = nil
    }

    private func captureOutcomeSnapshot() {
        var snapshot = courtState
        if phase == .actionResolving,
           let selectedPath = snapshot.movementPaths.first,
           let destination = selectedPath.points.last {
            // The made-three animation is attached after this snapshot, so the
            // rendered shooter must already be at the end of the selected play.
            snapshot = snapshot.movingKanny(to: destination)
        }
        outcomeCourtState = snapshot
        outcomeSituationTitle = situationTitle
        outcomeDefenseTitle = defenseTitle
    }

    private var isMadeThreeTerminalResult: Bool {
        guard let terminalResult = state?.terminalResult else { return false }
        if case .cleanShot(.threePoint, _) = terminalResult {
            return true
        }
        return false
    }

    private func attachMadeThreeAnimationIfNeeded() {
        guard isMadeThreeTerminalResult,
              let outcomeCourtState,
              let animation = Self.madeThreeAnimation(
                for: outcomeCourtState,
                possessionNumber: possessionNumber
              ),
              outcomeCourtState.madeThreeAnimation == nil else {
            return
        }

        self.outcomeCourtState = outcomeCourtState.withMadeThreeAnimation(animation)
    }

    static func madeThreeAnimation(
        for courtState: CourtSceneState,
        possessionNumber: Int
    ) -> MadeThreeAnimation? {
        guard let shooterID = courtState.players.first(where: \.isKanny)?.id else {
            return nil
        }
        return MadeThreeAnimation(
            id: UUID(),
            shooterID: shooterID,
            variant: MadeThreeVariant.forPossession(possessionNumber)
        )
    }

    private func clearOutcomeSnapshot() {
        outcomeCourtState = nil
        outcomeSituationTitle = nil
        outcomeDefenseTitle = nil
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

    private var latestDefenseTransition: DefensePatternTransition? {
        guard let currentDefensePattern,
              let previousDefenseID = state?.actionHistory.last?.defensivePatternID,
              previousDefenseID != currentDefensePattern.id,
              let previousDefense = defenseDefinition(for: previousDefenseID) else {
            return nil
        }

        return DefensePatternTransition(
            previousDefenseTitle: previousDefense.displayNameJP,
            currentDefenseTitle: currentDefensePattern.displayNameJP,
            transitionState: state?.actionHistory.last?.evaluation.result.situationTransitionState
        )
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
            return L10n.string("review.result.cleanShot", fallback: "Kannyに\(shotName(type))の\(shotQualityName(quality))が生まれた")
        case let .forcedShot(type, quality):
            return L10n.string("review.result.forcedShot", fallback: "Kannyは\(shotName(type))を\(shotQualityName(quality))で打たされた")
        case let .situationTransition(state, patternID, _):
            let patternName = defenseDefinition(for: patternID)?.displayNameJP ?? "次の守備"
            switch state {
            case .improved:
                return "守備の回収が遅れ、\(patternName)の有利な局面へ進んだ"
            case .stalled:
                return "守備が整い、\(patternName)の五分の局面へ進んだ"
            case .worsened:
                return "守備に先回りされ、\(patternName)の厳しい局面へ進んだ"
            }
        case let .advantage(level, _):
            return L10n.string("review.result.advantage", fallback: "\(advantageName(level))なアドバンテージを作り、次の局面へ進んだ")
        case .continuation:
            return L10n.string("review.result.continuation", fallback: "Kannyの受け口をつなぐ次の局面へ進んだ")
        case .worsenedSituation:
            return L10n.string("review.result.worsened", fallback: "守備がより厳しいパターンへ切り替わった")
        case .reset:
            return L10n.string("review.result.reset", fallback: "配置を整え直して次の局面へ進んだ")
        case .catchDenied:
            return L10n.string("review.result.catchDenied", fallback: "Kannyへのキャッチが消された")
        case .passStolen:
            return L10n.string("review.result.passStolen", fallback: "パスコースを読まれて奪われた")
        case .turnover:
            return L10n.string("review.result.turnover", fallback: "戦術的な不適合でポゼッションを失った")
        case .shotClockViolation:
            return L10n.string("review.result.shotClock", fallback: "ショットクロックが切れた")
        }
    }

    private func reviewResultDescription(_ result: TacticalResult) -> String {
        switch result {
        case let .cleanShot(type, _):
            return type == .threePoint ? "カニーが3Pを決めた" : "カニーがシュートを決めた"
        case .catchDenied:
            return "カニーへのパスが消され、ここで終了"
        case .passStolen:
            return "パスを奪われ、ここで終了"
        case .turnover:
            return "ボールを失い、ここで終了"
        case .shotClockViolation:
            return "ショットクロックが切れ、ここで終了"
        default:
            return resultDescription(result)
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

    private func movementPaths(for formation: FormationDefinition) -> [CourtMovementPathPresentation] {
        let cardID: TacticalCardID?
        if phase == .actionResolving {
            cardID = state?.selectedCardID
        } else if replayNonce > 0 {
            cardID = state?.actionHistory.last?.selectedCardID
        } else {
            cardID = nil
        }
        guard let cardID,
              let card = cardDefinition(for: cardID),
              let kannySpot = formation.players.first(where: { $0.role == .kanny })?.spot else {
            return []
        }
        let start = CourtLayout.displayPoint(for: kannySpot)
        let end: NormalizedCourtPoint
        switch card.category {
        case .backdoor, .straightCut, .curl:
            end = .init(x: 0.50, y: 0.62)
        case .flare, .relocate, .ghostScreen:
            end = .init(x: kannySpot == .leftWing ? 0.74 : 0.26, y: 0.54)
        case .pinDown, .reScreen, .screenFlip:
            end = .init(x: kannySpot == .leftCorner ? 0.35 : 0.65, y: 0.56)
        case .slip, .dribbleHandOff, .ballScreen, .hold:
            end = .init(x: 0.52, y: 0.51)
        }
        return [CourtMovementPathPresentation(
            id: "selected-path-\(card.id.rawValue)-\(replayNonce)",
            points: [start, end],
            label: card.displayNameJP
        )]
    }

    private func handle(_ error: Error) {
        errorMessage = error.localizedDescription.isEmpty
            ? L10n.string("error.game", fallback: "ゲームの状態を更新できませんでした。")
            : error.localizedDescription
    }
}
