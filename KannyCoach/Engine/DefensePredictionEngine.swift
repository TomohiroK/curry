import Foundation

enum DefensePredictionError: Error, Equatable, Sendable {
    case noLegalCards(SituationID)
}

struct DefensePredictionEngine: Sendable {
    private enum Weights {
        static let protectedRoute = 18
        static let recentChoice = 7
        static let hardDifficulty = 3
        static let minimumConfidence = 0.50
        static let maximumConfidence = 0.95
    }

    func predict(
        situation: SituationDefinition,
        cards: [TacticalCardDefinition],
        defense: DefensivePatternDefinition,
        difficulty: Difficulty,
        actionHistory: [ResolvedAction]
    ) throws -> DefensePrediction {
        guard !cards.isEmpty else {
            throw DefensePredictionError.noLegalCards(situation.id)
        }

        let scoredCards = cards.map { card in
            let protectedRouteMatch = !card.purposeTags.isDisjoint(with: defense.protectedTags)
            let repeatedChoiceCount = actionHistory.filter { $0.selectedCardID == card.id }.count
            let difficultyBias = difficulty == .hard ? Weights.hardDifficulty : 0
            let score = card.predictionPriority
                + (protectedRouteMatch ? Weights.protectedRoute : 0)
                + repeatedChoiceCount * Weights.recentChoice
                + difficultyBias
            return PredictionScore(
                card: card,
                score: score,
                protectedRouteMatch: protectedRouteMatch,
                repeatedChoiceCount: repeatedChoiceCount
            )
        }
        let ordered = scoredCards.sorted { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.card.id.rawValue < rhs.card.id.rawValue
        }
        guard let predicted = ordered.first else {
            throw DefensePredictionError.noLegalCards(situation.id)
        }

        let runnerUpScore = ordered.dropFirst().first?.score ?? 0
        let denominator = max(1, abs(predicted.score) + abs(runnerUpScore))
        let rawConfidence = Double(predicted.score - runnerUpScore) / Double(denominator) + Weights.minimumConfidence
        let confidence = min(Weights.maximumConfidence, max(Weights.minimumConfidence, rawConfidence))

        var rationaleTags = ["defensive_priors"]
        if predicted.protectedRouteMatch { rationaleTags.append("protected_route") }
        if predicted.repeatedChoiceCount > 0 { rationaleTags.append("recent_choice") }
        if difficulty == .hard { rationaleTags.append("hard_commitment") }
        return DefensePrediction(
            predictedActionID: predicted.card.id,
            confidence: confidence,
            rationaleTags: rationaleTags
        )
    }

    private struct PredictionScore: Sendable {
        let card: TacticalCardDefinition
        let score: Int
        let protectedRouteMatch: Bool
        let repeatedChoiceCount: Int
    }
}
