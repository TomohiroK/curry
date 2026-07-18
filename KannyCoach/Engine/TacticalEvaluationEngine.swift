import Foundation

enum TacticalEvaluationError: Error, Equatable, Sendable {
    case missingRule(SituationID, TacticalCardID)
    case illegalCard(SituationID, TacticalCardID)
    case invalidResult(TacticalResultDescriptorError)
}

struct TacticalEvaluationEngine: Sendable {
    private enum Rating {
        static let minimumStars = 1
        static let hardPenaltyStars = 1
        static let thirdBestRank = 3
    }

    func evaluate(
        context: TacticalEvaluationContext,
        content: ScenarioContent
    ) throws -> CardEvaluation {
        if let override = matchingOverride(for: context, in: content) {
            return override.forcedEvaluation
        }

        guard context.card.isLegal(in: context.situation) else {
            throw TacticalEvaluationError.illegalCard(context.situation.id, context.card.id)
        }
        guard let rule = context.situation.cardRules.first(where: { $0.cardID == context.card.id }) else {
            throw TacticalEvaluationError.missingRule(context.situation.id, context.card.id)
        }

        let predictionMatched = context.defensePrediction.predictedActionID == context.card.id
        let patternIsPoorMatch = poorPatternCompatibility(card: context.card, defense: context.defense)
        var descriptor = rule.baseResult
        var explanationFacts = rule.explanationFactIDs
        var appliedPenalty = false

        // Easy preserves valid defensive positioning, but it never adds a
        // punishment merely because the defense anticipated the player.
        if context.difficulty != .easy {
            if predictionMatched, let override = rule.predictionMatchOverride(for: context.difficulty) {
                descriptor = override.result
                explanationFacts.append(contentsOf: override.explanationFactIDs)
                appliedPenalty = true
            } else if patternIsPoorMatch, let override = rule.incompatiblePatternOverride(for: context.difficulty) {
                descriptor = override.result
                explanationFacts.append(contentsOf: override.explanationFactIDs)
                appliedPenalty = true
            }
        }

        var result: TacticalResult
        do {
            result = try descriptor.materialize()
        } catch let error as TacticalResultDescriptorError {
            throw TacticalEvaluationError.invalidResult(error)
        }

        // Hard-mode lower-ranked choices cannot turn into a favorable route
        // through an accidental content combination.
        if context.difficulty == .hard,
           rule.contextualRank >= Rating.thirdBestRank,
           !result.isTerminal {
            result = .turnover(.badTacticalFit)
            explanationFacts.append("hard_low_rank_denied")
            appliedPenalty = true
        }

        let stars: Int
        if context.difficulty == .hard && (appliedPenalty || rule.contextualRank >= Rating.thirdBestRank) {
            stars = Rating.hardPenaltyStars
        } else if appliedPenalty {
            stars = max(Rating.minimumStars, rule.stars - 1)
        } else {
            stars = rule.stars
        }

        return CardEvaluation(
            cardID: context.card.id,
            contextualRank: rule.contextualRank,
            stars: stars,
            result: result,
            actionDuration: context.card.baseExecutionDuration,
            nextSituationID: result.nextSituationID,
            explanationFactIDs: unique(explanationFacts)
        )
    }

    func poorPatternCompatibility(card: TacticalCardDefinition, defense: DefensivePatternDefinition) -> Bool {
        !card.vulnerableToTags.isDisjoint(with: defense.protectedTags)
            || !card.purposeTags.isDisjoint(with: defense.protectedTags)
    }

    private func matchingOverride(
        for context: TacticalEvaluationContext,
        in content: ScenarioContent
    ) -> SituationOverride? {
        content.overrides.first { override in
            override.situationID == context.situation.id
                && override.cardID == context.card.id
                && (override.defensePatternID == nil || override.defensePatternID == context.defense.id)
                && (override.difficulty == nil || override.difficulty == context.difficulty)
        }
    }

    private func unique(_ factIDs: [ExplanationFactID]) -> [ExplanationFactID] {
        var seen = Set<ExplanationFactID>()
        return factIDs.filter { seen.insert($0).inserted }
    }
}
