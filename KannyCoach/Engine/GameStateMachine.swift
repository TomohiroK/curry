import Foundation

enum GameStateMachineError: Error, Equatable, Sendable {
    case invalidContent(ContentValidationError)
    case missingInitialSituation(SituationID)
    case missingSituation(SituationID)
    case missingFormation(FormationID)
    case missingKannyPlayer(FormationID)
    case missingDefensePattern(DefensivePatternID)
    case missingStartingDefense(SituationID, Difficulty)
    case missingStartingClock(SituationID)
    case invalidPhase(expected: GamePhase, actual: GamePhase)
    case cardIsNotVisible(TacticalCardID)
    case choiceSet(ChoiceSetBuilderError)
    case prediction(DefensePredictionError)
    case evaluation(TacticalEvaluationError)
}

/// A UI-independent possession coordinator. The caller supplies monotonic
/// timestamps so rendering cadence cannot change tactical outcomes.
struct GameStateMachine: Sendable {
    private enum PossessionContinuationPolicy {
        static let maximumActionsBeforeForcedTurnover = 2
        static let secondChanceRanks = 2...4
        static let factID: ExplanationFactID = "second_chance_available"
    }

    private let content: ScenarioContent
    private let choiceSetBuilder: ChoiceSetBuilder
    private let predictionEngine: DefensePredictionEngine
    private let evaluationEngine: TacticalEvaluationEngine
    private var clock: ShotClockEngine
    private var decisionActivatedAt: TimeInterval?

    private(set) var state: GameState

    init(
        content: ScenarioContent,
        difficulty: Difficulty,
        metadata: GameMetadata = .initial,
        startingSituationID: SituationID? = nil,
        startingDefensePatternID: DefensivePatternID? = nil,
        startingShotClock: TimeInterval? = nil,
        validator: ContentValidator = ContentValidator()
    ) throws {
        do {
            try validator.validate(content)
        } catch let error as ContentValidationError {
            throw GameStateMachineError.invalidContent(error)
        }

        let requestedSituationID = startingSituationID ?? content.initialSituationID
        guard let initialSituation = content.situation(withID: requestedSituationID) else {
            if let startingSituationID {
                throw GameStateMachineError.missingSituation(startingSituationID)
            }
            throw GameStateMachineError.missingInitialSituation(content.initialSituationID)
        }
        guard let initialDefensePatternID = startingDefensePatternID ?? initialSituation.defensivePatternID(for: difficulty) else {
            throw GameStateMachineError.missingStartingDefense(initialSituation.id, difficulty)
        }
        guard let initialDefensePattern = content.defensivePattern(withID: initialDefensePatternID),
              initialDefensePattern.isCompatible(with: initialSituation.formationID),
              initialDefensePattern.courtDiagram(for: initialSituation.formationID) != nil else {
            throw GameStateMachineError.missingDefensePattern(initialDefensePatternID)
        }
        guard let startingClock = startingShotClock ?? initialSituation.startingShotClock else {
            throw GameStateMachineError.missingStartingClock(initialSituation.id)
        }

        self.content = content
        choiceSetBuilder = ChoiceSetBuilder()
        predictionEngine = DefensePredictionEngine()
        evaluationEngine = TacticalEvaluationEngine()
        clock = ShotClockEngine(startingClock: startingClock)
        decisionActivatedAt = nil
        state = GameState(
            phase: .situationPreview,
            difficulty: difficulty,
            currentSituationID: initialSituation.id,
            activeDefensePatternID: initialDefensePatternID,
            remainingClock: startingClock,
            isClockRunning: false,
            cardDisplayOrder: [],
            selectedCardID: nil,
            pendingResolution: nil,
            actionHistory: [],
            reviewRecords: [],
            terminalResult: nil,
            metadata: metadata
        )
    }

    static func loadBundledCore(
        difficulty: Difficulty,
        bundle: Bundle = .main,
        metadata: GameMetadata = .initial
    ) throws -> GameStateMachine {
        let content = try ContentLoader().loadBundledCore(from: bundle)
        return try GameStateMachine(content: content, difficulty: difficulty, metadata: metadata)
    }

    var currentSituation: SituationDefinition? {
        content.situation(withID: state.currentSituationID)
    }

    var currentDefensePattern: DefensivePatternDefinition? {
        content.defensivePattern(withID: state.activeDefensePatternID)
    }

    var currentCards: [TacticalCardDefinition] {
        state.cardDisplayOrder.compactMap { content.card(withID: $0) }
    }

    func cardDefinition(for cardID: TacticalCardID) -> TacticalCardDefinition? {
        content.card(withID: cardID)
    }

    mutating func beginCardReveal() throws {
        guard state.phase == .situationPreview else {
            throw GameStateMachineError.invalidPhase(expected: .situationPreview, actual: state.phase)
        }
        state.phase = .revealingCards
    }

    mutating func activateCards(at timestamp: TimeInterval) throws {
        guard state.phase == .revealingCards else {
            throw GameStateMachineError.invalidPhase(expected: .revealingCards, actual: state.phase)
        }
        guard let situation = currentSituation else {
            throw GameStateMachineError.missingSituation(state.currentSituationID)
        }
        do {
            state.cardDisplayOrder = try choiceSetBuilder.orderedCards(for: situation, in: content).map(\.id)
        } catch let error as ChoiceSetBuilderError {
            throw GameStateMachineError.choiceSet(error)
        }
        decisionActivatedAt = timestamp
        clock.start(at: timestamp)
        synchronizeClock()
        if clock.remaining == 0 {
            finishShotClockViolation()
        } else {
            state.phase = .decisionActive
        }
    }

    @discardableResult
    mutating func selectCard(_ cardID: TacticalCardID, at timestamp: TimeInterval) throws -> CardEvaluation {
        guard state.phase == .decisionActive else {
            throw GameStateMachineError.invalidPhase(expected: .decisionActive, actual: state.phase)
        }
        advance(to: timestamp)
        guard state.phase == .decisionActive else {
            throw GameStateMachineError.invalidPhase(expected: .decisionActive, actual: state.phase)
        }
        guard state.cardDisplayOrder.contains(cardID) else {
            throw GameStateMachineError.cardIsNotVisible(cardID)
        }
        guard let situation = currentSituation else {
            throw GameStateMachineError.missingSituation(state.currentSituationID)
        }
        guard let formation = content.formation(withID: situation.formationID) else {
            throw GameStateMachineError.missingFormation(situation.formationID)
        }
        guard let kannySpot = formation.players.first(where: { $0.role == .kanny })?.spot else {
            throw GameStateMachineError.missingKannyPlayer(formation.id)
        }
        guard let card = content.card(withID: cardID) else {
            throw GameStateMachineError.choiceSet(.unknownCard(situation.id, cardID))
        }
        guard let defense = currentDefensePattern else {
            throw GameStateMachineError.missingDefensePattern(state.activeDefensePatternID)
        }
        guard let decisionActivatedAt else {
            throw GameStateMachineError.invalidPhase(expected: .decisionActive, actual: state.phase)
        }

        let prediction: DefensePrediction
        do {
            prediction = try predictionEngine.predict(
                situation: situation,
                cards: currentCards,
                defense: defense,
                difficulty: state.difficulty,
                actionHistory: state.actionHistory
            )
        } catch let error as DefensePredictionError {
            throw GameStateMachineError.prediction(error)
        }

        let rawEvaluation: CardEvaluation
        do {
            rawEvaluation = try evaluationEngine.evaluate(
                context: TacticalEvaluationContext(
                    situation: situation,
                    card: card,
                    defense: defense,
                    defensePrediction: prediction,
                    difficulty: state.difficulty,
                    remainingClock: clock.remaining,
                    actionHistory: state.actionHistory
                ),
                content: content
            )
        } catch let error as TacticalEvaluationError {
            throw GameStateMachineError.evaluation(error)
        }
        let evaluation = preserveSecondChance(
            for: rawEvaluation,
            using: situation.cardRules.first(where: { $0.cardID == cardID }),
            in: situation
        )

        let decisionElapsed = max(0, timestamp - decisionActivatedAt)
        let snapshot = SituationSnapshot(
            situationID: situation.id,
            formationID: situation.formationID,
            kannySpot: kannySpot,
            ballHandlerRole: situation.ballHandlerRole,
            stateTags: situation.stateTags,
            defensivePatternID: defense.id,
            remainingClock: clock.remaining
        )
        let betterAlternativeCardID = situation.cardRules
            .first(where: { $0.contextualRank == 1 && $0.cardID != cardID })?
            .cardID
        state.pendingResolution = PendingResolution(
            selectedCardID: cardID,
            evaluation: evaluation,
            defensePrediction: prediction,
            defensivePatternID: defense.id,
            snapshot: snapshot,
            selectionTimestamp: timestamp,
            resolutionTimestamp: timestamp + evaluation.actionDuration,
            decisionElapsed: decisionElapsed,
            startingClock: snapshot.remainingClock + decisionElapsed,
            betterAlternativeCardID: betterAlternativeCardID
        )
        state.selectedCardID = cardID
        state.phase = .actionResolving
        return evaluation
    }

    /// Advance with a monotonic timestamp. Once an authored action duration is
    /// reached, its tactical transition settles without waiting for a render frame.
    mutating func advance(to timestamp: TimeInterval) {
        switch state.phase {
        case .decisionActive:
            let tick = clock.advance(to: timestamp)
            synchronizeClock()
            if tick.didExpire {
                finishShotClockViolation()
            }
        case .actionResolving:
            guard let pendingResolution = state.pendingResolution else {
                finishShotClockViolation()
                return
            }
            let logicalTimestamp = min(timestamp, pendingResolution.resolutionTimestamp)
            let tick = clock.advance(to: logicalTimestamp)
            synchronizeClock()
            if tick.didExpire {
                finishShotClockViolation(using: pendingResolution)
            } else if timestamp >= pendingResolution.resolutionTimestamp {
                settlePendingResolution(pendingResolution)
            }
        case .situationPreview, .revealingCards, .situationSettling, .possessionEnded, .review:
            break
        }
    }

    mutating func settleAction(at timestamp: TimeInterval) {
        advance(to: timestamp)
    }

    /// Restores the authored result before it is exposed as the next readable situation.
    /// This protects the interaction boundary from stale presentation state.
    mutating func reconcileSituationPreview(with evaluation: CardEvaluation) throws {
        guard state.phase == .situationPreview else {
            throw GameStateMachineError.invalidPhase(expected: .situationPreview, actual: state.phase)
        }
        guard let nextSituationID = evaluation.nextSituationID else { return }
        guard let nextSituation = content.situation(withID: nextSituationID) else {
            throw GameStateMachineError.missingSituation(nextSituationID)
        }
        let nextDefensePatternID = evaluation.result.nextDefensePatternID
            ?? nextSituation.defensivePatternID(for: state.difficulty)
        guard let nextDefensePatternID,
              let nextDefensePattern = content.defensivePattern(withID: nextDefensePatternID),
              nextDefensePattern.isCompatible(with: nextSituation.formationID),
              nextDefensePattern.courtDiagram(for: nextSituation.formationID) != nil else {
            throw GameStateMachineError.missingDefensePattern(nextDefensePatternID ?? "missing")
        }
        guard state.currentSituationID != nextSituationID
                || state.activeDefensePatternID != nextDefensePatternID else {
            return
        }
        state.currentSituationID = nextSituationID
        state.activeDefensePatternID = nextDefensePatternID
        state.cardDisplayOrder = []
        state.selectedCardID = nil
        state.pendingResolution = nil
        decisionActivatedAt = nil
    }

    mutating func enterReview() throws {
        guard state.phase == .possessionEnded else {
            throw GameStateMachineError.invalidPhase(expected: .possessionEnded, actual: state.phase)
        }
        state.phase = .review
    }

    mutating func reset(
        startingAt startingSituationID: SituationID? = nil,
        defensePatternID startingDefensePatternID: DefensivePatternID? = nil,
        startingShotClock: TimeInterval? = nil
    ) throws {
        let requestedSituationID = startingSituationID ?? content.initialSituationID
        guard let initialSituation = content.situation(withID: requestedSituationID) else {
            if let startingSituationID {
                throw GameStateMachineError.missingSituation(startingSituationID)
            }
            throw GameStateMachineError.missingInitialSituation(content.initialSituationID)
        }
        guard let initialDefensePatternID = startingDefensePatternID ?? initialSituation.defensivePatternID(for: state.difficulty) else {
            throw GameStateMachineError.missingStartingDefense(initialSituation.id, state.difficulty)
        }
        guard let initialDefensePattern = content.defensivePattern(withID: initialDefensePatternID),
              initialDefensePattern.isCompatible(with: initialSituation.formationID),
              initialDefensePattern.courtDiagram(for: initialSituation.formationID) != nil else {
            throw GameStateMachineError.missingDefensePattern(initialDefensePatternID)
        }
        guard let startingClock = startingShotClock ?? initialSituation.startingShotClock else {
            throw GameStateMachineError.missingStartingClock(initialSituation.id)
        }
        clock.reset(to: startingClock)
        decisionActivatedAt = nil
        state.phase = .situationPreview
        state.currentSituationID = initialSituation.id
        state.activeDefensePatternID = initialDefensePatternID
        state.cardDisplayOrder = []
        state.selectedCardID = nil
        state.pendingResolution = nil
        state.actionHistory = []
        state.reviewRecords = []
        state.terminalResult = nil
        state.metadata.possessionNumber += 1
        synchronizeClock()
    }

    private mutating func settlePendingResolution(_ pendingResolution: PendingResolution) {
        state.phase = .situationSettling
        appendReview(for: pendingResolution, evaluation: pendingResolution.evaluation)
        state.actionHistory.append(ResolvedAction(
            id: UUID(),
            situationID: pendingResolution.snapshot.situationID,
            selectedCardID: pendingResolution.selectedCardID,
            evaluation: pendingResolution.evaluation,
            defensePrediction: pendingResolution.defensePrediction,
            defensivePatternID: pendingResolution.defensivePatternID,
            clockBreakdown: clockBreakdown(for: pendingResolution, actionDuration: pendingResolution.evaluation.actionDuration)
        ))

        if pendingResolution.evaluation.result.isTerminal {
            finishTerminal(result: pendingResolution.evaluation.result)
            return
        }
        guard let nextSituationID = pendingResolution.evaluation.nextSituationID,
              let nextSituation = content.situation(withID: nextSituationID) else {
            finishTerminal(result: .turnover(.badTacticalFit))
            return
        }

        let nextDefensePatternID = pendingResolution.evaluation.result.nextDefensePatternID
            ?? nextSituation.defensivePatternID(for: state.difficulty)
        guard let nextDefensePatternID,
              let nextDefensePattern = content.defensivePattern(withID: nextDefensePatternID),
              nextDefensePattern.isCompatible(with: nextSituation.formationID),
              nextDefensePattern.courtDiagram(for: nextSituation.formationID) != nil else {
            finishTerminal(result: .turnover(.badTacticalFit))
            return
        }

        _ = clock.pause(at: pendingResolution.resolutionTimestamp)
        synchronizeClock()
        state.currentSituationID = nextSituationID
        state.activeDefensePatternID = nextDefensePatternID
        state.cardDisplayOrder = []
        state.selectedCardID = nil
        state.pendingResolution = nil
        decisionActivatedAt = nil
        state.phase = .situationPreview
    }

    /// A defended secondary read should still show the next court unless the
    /// authored base rule itself ends the possession. This keeps a difficult
    /// prediction from erasing the playable second chance.
    private func preserveSecondChance(
        for evaluation: CardEvaluation,
        using rule: SituationCardRule?,
        in situation: SituationDefinition
    ) -> CardEvaluation {
        if case .forcedShot = evaluation.result {
            return forcedShotContinuation(
                for: evaluation,
                selectedCardID: evaluation.cardID,
                in: situation,
                rule: rule
            )
        }

        guard PossessionContinuationPolicy.secondChanceRanks.contains(evaluation.contextualRank),
              evaluation.result.isTerminal,
              let rule,
              let authoredContinuation = try? rule.baseResult.materialize(),
              !authoredContinuation.isTerminal else {
            return evaluation
        }

        let factIDs = uniqueExplanationFacts(
            rule.explanationFactIDs + [PossessionContinuationPolicy.factID]
        )
        return CardEvaluation(
            cardID: evaluation.cardID,
            contextualRank: evaluation.contextualRank,
            stars: evaluation.stars,
            result: authoredContinuation,
            actionDuration: evaluation.actionDuration,
            nextSituationID: authoredContinuation.nextSituationID,
            explanationFactIDs: factIDs
        )
    }

    /// `forcedShot` was a placeholder result, not a readable court state.
    /// Keep the possession alive through a distinct defensive response so every
    /// displayed result corresponds to an authored game situation.
    private func forcedShotContinuation(
        for evaluation: CardEvaluation,
        selectedCardID: TacticalCardID,
        in situation: SituationDefinition,
        rule: SituationCardRule?
    ) -> CardEvaluation {
        let result: TacticalResult
        if state.actionHistory.count >= PossessionContinuationPolicy.maximumActionsBeforeForcedTurnover {
            result = .turnover(.forcedPickup)
        } else {
            result = nextSituationAfterDefendedAction(
                cardID: selectedCardID,
                currentSituationID: situation.id
            )
        }

        let factIDs = uniqueExplanationFacts(
            (rule?.explanationFactIDs ?? []) + [PossessionContinuationPolicy.factID]
        )
        return CardEvaluation(
            cardID: evaluation.cardID,
            contextualRank: evaluation.contextualRank,
            stars: evaluation.stars,
            result: result,
            actionDuration: evaluation.actionDuration,
            nextSituationID: result.nextSituationID,
            explanationFactIDs: factIDs
        )
    }

    private func nextSituationAfterDefendedAction(
        cardID: TacticalCardID,
        currentSituationID: SituationID
    ) -> TacticalResult {
        switch cardID.rawValue {
        case "curl":
            if currentSituationID == "rescreen_switch" {
                return .situationTransition(.worsened, "switch_ready", "relocate_window")
            }
            return .situationTransition(.stalled, "switch", "rescreen_switch")
        case "relocate":
            if currentSituationID == "flare_help" {
                return .situationTransition(.worsened, "switch_ready", "relocate_window")
            }
            return .situationTransition(.worsened, "weak_side", "flare_help")
        case "hold":
            if currentSituationID == "hold_ice" {
                return .situationTransition(.worsened, "switch_ready", "relocate_window")
            }
            return .situationTransition(.worsened, "ice", "hold_ice")
        default:
            return .situationTransition(.worsened, "switch_ready", "relocate_window")
        }
    }

    private func uniqueExplanationFacts(_ factIDs: [ExplanationFactID]) -> [ExplanationFactID] {
        var seen = Set<ExplanationFactID>()
        return factIDs.filter { seen.insert($0).inserted }
    }

    private mutating func finishShotClockViolation(using pendingResolution: PendingResolution? = nil) {
        let evaluation: CardEvaluation?
        if let pendingResolution {
            let availableActionTime = max(0, pendingResolution.startingClock - pendingResolution.decisionElapsed)
            let elapsedActionTime = min(pendingResolution.evaluation.actionDuration, availableActionTime)
            evaluation = CardEvaluation(
                cardID: pendingResolution.evaluation.cardID,
                contextualRank: pendingResolution.evaluation.contextualRank,
                stars: pendingResolution.evaluation.stars,
                result: .shotClockViolation,
                actionDuration: elapsedActionTime,
                nextSituationID: nil,
                explanationFactIDs: pendingResolution.evaluation.explanationFactIDs + ["shot_clock_expired"]
            )
            appendReview(for: pendingResolution, evaluation: evaluation!)
            state.actionHistory.append(ResolvedAction(
                id: UUID(),
                situationID: pendingResolution.snapshot.situationID,
                selectedCardID: pendingResolution.selectedCardID,
                evaluation: evaluation!,
                defensePrediction: pendingResolution.defensePrediction,
                defensivePatternID: pendingResolution.defensivePatternID,
                clockBreakdown: clockBreakdown(for: pendingResolution, actionDuration: elapsedActionTime)
            ))
        } else {
            evaluation = nil
        }
        clock.stop()
        synchronizeClock()
        state.terminalResult = evaluation?.result ?? .shotClockViolation
        state.cardDisplayOrder = []
        state.selectedCardID = nil
        state.pendingResolution = nil
        decisionActivatedAt = nil
        state.phase = .possessionEnded
    }

    private mutating func finishTerminal(result: TacticalResult) {
        clock.stop()
        synchronizeClock()
        if case .cleanShot(let shotType, _) = result {
            state.metadata.score.kannyTeam += shotType.pointValue
        }
        state.terminalResult = result
        state.cardDisplayOrder = []
        state.selectedCardID = nil
        state.pendingResolution = nil
        decisionActivatedAt = nil
        state.phase = .possessionEnded
    }

    private mutating func appendReview(for pendingResolution: PendingResolution, evaluation: CardEvaluation) {
        state.reviewRecords.append(ReviewRecord(
            id: UUID(),
            snapshot: pendingResolution.snapshot,
            selectedCardID: pendingResolution.selectedCardID,
            evaluation: evaluation,
            defensePrediction: pendingResolution.defensePrediction,
            defensivePatternID: pendingResolution.defensivePatternID,
            betterAlternativeCardID: pendingResolution.betterAlternativeCardID,
            clockBreakdown: clockBreakdown(for: pendingResolution, actionDuration: evaluation.actionDuration)
        ))
    }

    private func clockBreakdown(for pendingResolution: PendingResolution, actionDuration: TimeInterval) -> ClockBreakdown {
        ClockBreakdown(
            startingClock: pendingResolution.startingClock,
            decisionElapsed: pendingResolution.decisionElapsed,
            actionDuration: actionDuration,
            remainingClock: clock.remaining
        )
    }

    private mutating func synchronizeClock() {
        state.remainingClock = clock.remaining
        state.isClockRunning = clock.isRunning
    }
}
