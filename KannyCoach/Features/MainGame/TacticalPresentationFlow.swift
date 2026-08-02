import Foundation

/// Keeps the player-facing sequence independent from the tactical engine's
/// simulation phases, so a hand can never bypass the situation it responds to.
enum TacticalPresentationStage: Equatable, Sendable {
    case idle
    case situationBrief
    case revealingOptions
    case choosingOption
    case resolvingAction
    case celebratingMadeThree
    case showingOutcome
    case awaitingNextSituation
    case readyForReview
}

struct TacticalPresentationTiming: Equatable, Sendable {
    let cardRevealDelay: UInt64
    let outcomeDwell: UInt64
    let madeThreeDwell: UInt64
    let nextSituationDelay: UInt64

    init(
        cardRevealDelay: UInt64,
        outcomeDwell: UInt64,
        madeThreeDwell: UInt64 = 1_280_000_000,
        nextSituationDelay: UInt64 = 750_000_000
    ) {
        self.cardRevealDelay = cardRevealDelay
        self.outcomeDwell = outcomeDwell
        self.madeThreeDwell = madeThreeDwell
        self.nextSituationDelay = nextSituationDelay
    }

    static let live = TacticalPresentationTiming(
        cardRevealDelay: 260_000_000,
        outcomeDwell: 1_400_000_000,
        madeThreeDwell: 1_280_000_000,
        nextSituationDelay: 750_000_000
    )
}

struct GameSituationBrief: Equatable, Sendable {
    /// Stage one is the authored starting defense. Every resolved action opens the next stage.
    let stageNumber: Int
    let situationID: SituationID
    let formationID: FormationID
    let situationTitle: String
    let defenseTitle: String
    let defenseDescription: String
    let readPoint: String
    let defenseTransition: DefensePatternTransition?
}

/// A concise state change, not instructional copy. It stays visible because
/// recognizing a new defense is required before the player can choose a tactic.
struct DefensePatternTransition: Equatable, Sendable {
    let previousDefenseTitle: String
    let currentDefenseTitle: String
    let transitionState: SituationTransitionState?
}
