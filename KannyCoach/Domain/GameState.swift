import Foundation

struct ScoreState: Codable, Equatable, Sendable {
    var kannyTeam: Int
    var opponent: Int

    static let zero = ScoreState(kannyTeam: 0, opponent: 0)
}

struct GameMetadata: Codable, Equatable, Sendable {
    var possessionNumber: Int
    var period: Int
    var gameClock: TimeInterval?
    var score: ScoreState

    static let initial = GameMetadata(
        possessionNumber: 1,
        period: 1,
        gameClock: nil,
        score: .zero
    )
}

struct SituationSnapshot: Codable, Equatable, Sendable {
    let situationID: SituationID
    let formationID: FormationID
    let kannySpot: TacticalSpot
    let ballHandlerRole: PlayerRole
    let stateTags: Set<TacticalTag>
    let defensivePatternID: DefensivePatternID
    let remainingClock: TimeInterval
}

struct ClockBreakdown: Codable, Equatable, Sendable {
    let startingClock: TimeInterval
    let decisionElapsed: TimeInterval
    let actionDuration: TimeInterval
    let remainingClock: TimeInterval
}

struct ResolvedAction: Codable, Equatable, Sendable, Identifiable {
    let id: UUID
    let situationID: SituationID
    let selectedCardID: TacticalCardID
    let evaluation: CardEvaluation
    let defensePrediction: DefensePrediction
    let defensivePatternID: DefensivePatternID
    let clockBreakdown: ClockBreakdown
}

struct ReviewRecord: Codable, Equatable, Sendable, Identifiable {
    let id: UUID
    let snapshot: SituationSnapshot
    let selectedCardID: TacticalCardID
    let evaluation: CardEvaluation
    let defensePrediction: DefensePrediction
    let defensivePatternID: DefensivePatternID
    let betterAlternativeCardID: TacticalCardID?
    let clockBreakdown: ClockBreakdown
}

struct PendingResolution: Codable, Equatable, Sendable {
    let selectedCardID: TacticalCardID
    let evaluation: CardEvaluation
    let defensePrediction: DefensePrediction
    let defensivePatternID: DefensivePatternID
    let snapshot: SituationSnapshot
    let selectionTimestamp: TimeInterval
    let resolutionTimestamp: TimeInterval
    let decisionElapsed: TimeInterval
    let startingClock: TimeInterval
    let betterAlternativeCardID: TacticalCardID?
}

struct GameState: Codable, Equatable, Sendable {
    var phase: GamePhase
    var difficulty: Difficulty
    var currentSituationID: SituationID
    var activeDefensePatternID: DefensivePatternID
    var remainingClock: TimeInterval
    var isClockRunning: Bool
    var cardDisplayOrder: [TacticalCardID]
    var selectedCardID: TacticalCardID?
    var pendingResolution: PendingResolution?
    var actionHistory: [ResolvedAction]
    var reviewRecords: [ReviewRecord]
    var terminalResult: TacticalResult?
    var metadata: GameMetadata
}
