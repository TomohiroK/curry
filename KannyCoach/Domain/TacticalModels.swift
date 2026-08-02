import Foundation

enum GamePhase: String, Codable, CaseIterable, Sendable {
    case situationPreview
    case revealingCards
    case decisionActive
    case actionResolving
    case situationSettling
    case possessionEnded
    case review
}

enum Difficulty: String, Codable, CaseIterable, Sendable {
    case easy
    case normal
    case hard
}

enum TacticalSpot: String, Codable, CaseIterable, Sendable {
    case top
    case leftSlot
    case rightSlot
    case leftWing
    case rightWing
    case leftCorner
    case rightCorner
    case leftBlock
    case rightBlock
    case leftDunker
    case rightDunker
    case restrictedArea
    case nail
    case leftElbow
    case rightElbow
    case leftScreenPoint
    case rightScreenPoint
}

enum PlayerRole: String, Codable, CaseIterable, Sendable {
    case kanny
    case primaryBallHandler
    case wing
    case screener
    case big
    case pointOfAttackDefender
    case helperDefender
    case rimProtector
}

enum OffensiveCategory: String, Codable, CaseIterable, Sendable {
    case pinDown
    case flare
    case backdoor
    case curl
    case relocate
    case reScreen
    case ghostScreen
    case slip
    case dribbleHandOff
    case ballScreen
    case screenFlip
    case hold
    case straightCut
}

enum DefensiveFamily: String, Codable, CaseIterable, Sendable {
    case flat
    case basicChase
    case topLock
    case switchDefense
    case showAndRecover
    case drop
    case blitz
    case ice
    case lowManHelp
    case weakSide
    case xOut
    case preSwitch
    case scramSwitch
    case doubleTeam
    case ballDeny
    case faceGuard
    case isolationDeny
}

enum FacingDirection: String, Codable, CaseIterable, Sendable {
    case left
    case right
    case towardBasket
    case awayFromBasket
}

enum BallHand: String, Codable, CaseIterable, Sendable {
    case left
    case right
    case both
}

enum ActionIntensity: String, Codable, CaseIterable, Sendable {
    case low
    case medium
    case high
}

enum PlayerAction: String, Codable, CaseIterable, Sendable {
    case idle
    case run
    case dribble
    case crossover
    case pass
    case `catch`
    case catchDenied
    case jumpShot
    case catchAndShoot
    case pullUpJumpShot
    case layup
    case forcedShot
    case screenSet
    case screenHold
    case screenRelease
    case slip
    case ghost
    case defensiveIdle
    case defensiveSlide
    case chase
    case topLockStance
    case switchAction
    case show
    case drop
    case help
    case tag
    case xOut
    case closeout
    case deny
    case doubleTeamTrap
    case steal
    case block
}

enum MovementPathType: String, Codable, CaseIterable, Sendable {
    case straightCut
    case curl
    case flare
    case backdoor
    case relocate
    case screenApproach
    case slip
    case ghost
    case reScreenArc
    case defensiveSlide
    case chase
    case closeout
    case help
    case recover
    case switchExchange
}

enum ShotType: String, Codable, CaseIterable, Sendable {
    case threePoint
    case midRange
    case floater
    case layup

    var pointValue: Int {
        switch self {
        case .threePoint: 3
        case .midRange, .floater, .layup: 2
        }
    }
}

enum ShotQuality: String, Codable, CaseIterable, Sendable {
    case wideOpen
    case open
    case lightlyContested
    case heavilyContested
}

enum AdvantageLevel: String, Codable, CaseIterable, Sendable {
    case slight
    case clear
    case decisive
}

enum TurnoverReason: String, Codable, CaseIterable, Sendable {
    case badTacticalFit
    case deniedPassingLane
    case forcedPickup
    case offensiveFoul
    case clockExpired
}

enum GlossaryCategory: String, Codable, CaseIterable, Sendable {
    case offense
    case defense
    case screen
    case cut
    case help
    case rotation
}

struct FormationPlayer: Codable, Equatable, Hashable, Sendable, Identifiable {
    let id: String
    let role: PlayerRole
    let spot: TacticalSpot
    let facing: FacingDirection
}

struct FormationDefinition: Codable, Equatable, Sendable, Identifiable {
    let id: FormationID
    let displayNameJP: String
    let displayNameEN: String
    let players: [FormationPlayer]

    var availableRoles: Set<PlayerRole> {
        Set(players.map(\.role))
    }
}

struct TacticalCardDefinition: Codable, Equatable, Sendable, Identifiable {
    let id: TacticalCardID
    let displayNameJP: String
    let displayNameEN: String
    let category: OffensiveCategory
    let purposeTags: Set<TacticalTag>
    let legalFormationIDs: Set<FormationID>
    let requiredStateTags: Set<TacticalTag>
    let forbiddenStateTags: Set<TacticalTag>
    let requiredRoles: Set<PlayerRole>
    let vulnerableToTags: Set<TacticalTag>
    let predictionPriority: Int
    let baseExecutionDuration: TimeInterval
    let movementSequenceID: MovementSequenceID
    let glossaryEntryID: GlossaryEntryID
    let iconAssetID: AssetID?

    func isLegal(in situation: SituationDefinition) -> Bool {
        let formationIsLegal = legalFormationIDs.isEmpty || legalFormationIDs.contains(situation.formationID)
        let requiredTagsPresent = requiredStateTags.isSubset(of: situation.stateTags)
        let forbiddenTagsAbsent = forbiddenStateTags.isDisjoint(with: situation.stateTags)
        let rolesPresent = requiredRoles.isSubset(of: situation.availableRoles)
        return formationIsLegal && requiredTagsPresent && forbiddenTagsAbsent && rolesPresent
    }
}

struct SituationChoiceSet: Codable, Equatable, Sendable {
    let situationID: SituationID
    let cardIDs: [TacticalCardID]
    let displayOrderSeed: UInt64
}

/// Describes the fixed role a defender performs in a top-down court diagram.
/// The renderer must never infer placement or facing from free-form tags.
enum DefensiveCoverageKind: String, Codable, CaseIterable, Sendable {
    case man
    case help
    case doubleTeam
    case rimProtection
}

/// An unclamped point in the authored tactical plane. Validation happens before
/// this data is converted to a display coordinate, so malformed content cannot
/// be silently moved back inside the court.
struct CourtPlanPoint: Codable, Equatable, Hashable, Sendable {
    let x: CGFloat
    let y: CGFloat

    func distance(to other: CourtPlanPoint) -> CGFloat {
        hypot(x - other.x, y - other.y)
    }
}

/// One defender on the canonical, top-down court diagram for a formation.
struct DefensiveCourtDiagramPlacement: Codable, Equatable, Sendable, Identifiable {
    let assignmentID: String
    let targetRole: PlayerRole
    let coverageKind: DefensiveCoverageKind
    let isPrimaryCoverage: Bool
    let position: CourtPlanPoint

    var id: String { assignmentID }
}

/// The complete defensive diagram for one exact offensive formation.
/// A pattern can intentionally concede a role (for example during a trap), but
/// that concession must be explicit rather than an accidental missing marker.
struct DefensiveCourtDiagram: Codable, Equatable, Sendable, Identifiable {
    let formationID: FormationID
    let placements: [DefensiveCourtDiagramPlacement]
    let concededRoles: Set<PlayerRole>

    var id: FormationID { formationID }
}

struct DefenderAssignment: Codable, Equatable, Sendable, Identifiable {
    let id: String
    let defenderRole: PlayerRole
    /// Tags are instructional metadata only; courtDiagrams own all spatial data.
    let responsibilityTags: Set<TacticalTag>
}

struct PredictionResponseRule: Codable, Equatable, Sendable {
    let predictedPurposeTag: TacticalTag?
    let responsePatternID: DefensivePatternID?
    let difficulty: Difficulty?
    let rationaleTag: String
}

struct DefensivePatternDefinition: Codable, Equatable, Sendable, Identifiable {
    let id: DefensivePatternID
    let displayNameJP: String
    let displayNameEN: String
    let family: DefensiveFamily
    let compatibleFormationIDs: Set<FormationID>
    let assignments: [DefenderAssignment]
    let courtDiagrams: [DefensiveCourtDiagram]
    let protectedTags: Set<TacticalTag>
    let concededTags: Set<TacticalTag>
    let predictionResponseRules: [PredictionResponseRule]
    let glossaryEntryID: GlossaryEntryID
    let basePatternID: DefensivePatternID?
    let meaningfulDifference: String?
    let iconAssetID: AssetID?

    func isCompatible(with formationID: FormationID) -> Bool {
        compatibleFormationIDs.isEmpty || compatibleFormationIDs.contains(formationID)
    }

    func courtDiagram(for formationID: FormationID) -> DefensiveCourtDiagram? {
        courtDiagrams.first(where: { $0.formationID == formationID })
    }
}

struct DifficultyDefensePattern: Codable, Equatable, Sendable {
    let difficulty: Difficulty
    let defensivePatternID: DefensivePatternID
}

struct SituationDefinition: Codable, Equatable, Sendable, Identifiable {
    let id: SituationID
    let displayNameJP: String
    let displayNameEN: String
    let formationID: FormationID
    let kannySpot: TacticalSpot
    let ballHandlerRole: PlayerRole
    let availableRoles: Set<PlayerRole>
    let stateTags: Set<TacticalTag>
    let startingDefensivePatterns: [DifficultyDefensePattern]
    let choiceSet: SituationChoiceSet
    let cardRules: [SituationCardRule]
    let startingShotClock: TimeInterval?
    let summaryFactIDs: [ExplanationFactID]

    func defensivePatternID(for difficulty: Difficulty) -> DefensivePatternID? {
        startingDefensivePatterns.first(where: { $0.difficulty == difficulty })?.defensivePatternID
    }
}

struct DifficultyResultOverride: Codable, Equatable, Sendable {
    let difficulty: Difficulty
    let result: TacticalResultDescriptor
    let explanationFactIDs: [ExplanationFactID]
}

struct SituationCardRule: Codable, Equatable, Sendable {
    let cardID: TacticalCardID
    let contextualRank: Int
    let stars: Int
    let baseResult: TacticalResultDescriptor
    let predictionMatchOverrides: [DifficultyResultOverride]
    let incompatiblePatternOverrides: [DifficultyResultOverride]
    let explanationFactIDs: [ExplanationFactID]

    func predictionMatchOverride(for difficulty: Difficulty) -> DifficultyResultOverride? {
        predictionMatchOverrides.first(where: { $0.difficulty == difficulty })
    }

    func incompatiblePatternOverride(for difficulty: Difficulty) -> DifficultyResultOverride? {
        incompatiblePatternOverrides.first(where: { $0.difficulty == difficulty })
    }
}

/// The player-facing change in the next court state. A transition is not
/// inferred from card rank because the defense response is authored data.
enum SituationTransitionState: String, Codable, CaseIterable, Sendable {
    case improved
    case stalled
    case worsened
}

enum TacticalResultKind: String, Codable, CaseIterable, Sendable {
    case cleanShot
    case forcedShot
    case advantage
    case situationTransition
    case continuation
    case worsenedSituation
    case reset
    case catchDenied
    case passStolen
    case turnover
    case shotClockViolation
}

struct TacticalResultDescriptor: Codable, Equatable, Sendable {
    let kind: TacticalResultKind
    let shotType: ShotType?
    let shotQuality: ShotQuality?
    let advantageLevel: AdvantageLevel?
    let transitionState: SituationTransitionState?
    let nextSituationID: SituationID?
    let defensivePatternID: DefensivePatternID?
    let turnoverReason: TurnoverReason?

    func materialize() throws -> TacticalResult {
        switch kind {
        case .cleanShot:
            guard let shotType, let shotQuality else { throw TacticalResultDescriptorError.missingShotFields(kind) }
            return .cleanShot(shotType, shotQuality)
        case .forcedShot:
            guard let shotType, let shotQuality else { throw TacticalResultDescriptorError.missingShotFields(kind) }
            return .forcedShot(shotType, shotQuality)
        case .advantage:
            guard let advantageLevel, let nextSituationID else { throw TacticalResultDescriptorError.missingTransitionFields(kind) }
            return .advantage(advantageLevel, nextSituationID)
        case .situationTransition:
            guard let transitionState, let defensivePatternID, let nextSituationID else {
                throw TacticalResultDescriptorError.missingTransitionFields(kind)
            }
            return .situationTransition(transitionState, defensivePatternID, nextSituationID)
        case .continuation:
            guard let nextSituationID else { throw TacticalResultDescriptorError.missingTransitionFields(kind) }
            return .continuation(nextSituationID)
        case .worsenedSituation:
            guard let defensivePatternID, let nextSituationID else { throw TacticalResultDescriptorError.missingTransitionFields(kind) }
            return .worsenedSituation(defensivePatternID, nextSituationID)
        case .reset:
            guard let nextSituationID else { throw TacticalResultDescriptorError.missingTransitionFields(kind) }
            return .reset(nextSituationID)
        case .catchDenied:
            return .catchDenied
        case .passStolen:
            return .passStolen
        case .turnover:
            guard let turnoverReason else { throw TacticalResultDescriptorError.missingTurnoverReason }
            return .turnover(turnoverReason)
        case .shotClockViolation:
            return .shotClockViolation
        }
    }
}

enum TacticalResultDescriptorError: Error, Equatable, Sendable {
    case missingShotFields(TacticalResultKind)
    case missingTransitionFields(TacticalResultKind)
    case missingTurnoverReason
}

enum TacticalResult: Codable, Equatable, Sendable {
    case cleanShot(ShotType, ShotQuality)
    case forcedShot(ShotType, ShotQuality)
    case advantage(AdvantageLevel, SituationID)
    case situationTransition(SituationTransitionState, DefensivePatternID, SituationID)
    case continuation(SituationID)
    case worsenedSituation(DefensivePatternID, SituationID)
    case reset(SituationID)
    case catchDenied
    case passStolen
    case turnover(TurnoverReason)
    case shotClockViolation

    private enum CodingKeys: String, CodingKey {
        case kind
        case shotType
        case shotQuality
        case advantageLevel
        case transitionState
        case nextSituationID
        case defensivePatternID
        case turnoverReason
    }

    var isTerminal: Bool {
        switch self {
        case .cleanShot, .forcedShot, .catchDenied, .passStolen, .turnover, .shotClockViolation:
            true
        case .advantage, .situationTransition, .continuation, .worsenedSituation, .reset:
            false
        }
    }

    var nextSituationID: SituationID? {
        switch self {
        case .advantage(_, let situationID), .situationTransition(_, _, let situationID), .continuation(let situationID), .worsenedSituation(_, let situationID), .reset(let situationID):
            situationID
        case .cleanShot, .forcedShot, .catchDenied, .passStolen, .turnover, .shotClockViolation:
            nil
        }
    }

    var isAdvantageousContinuation: Bool {
        switch self {
        case .advantage, .situationTransition(.improved, _, _): true
        case .cleanShot, .forcedShot, .situationTransition, .continuation, .worsenedSituation, .reset, .catchDenied, .passStolen, .turnover, .shotClockViolation: false
        }
    }

    /// Nonterminal results can explicitly prescribe the next defensive
    /// diagram; legacy continuations keep using the situation default.
    var nextDefensePatternID: DefensivePatternID? {
        switch self {
        case .situationTransition(_, let patternID, _), .worsenedSituation(let patternID, _): patternID
        case .cleanShot, .forcedShot, .advantage, .continuation, .reset, .catchDenied, .passStolen, .turnover, .shotClockViolation: nil
        }
    }

    var situationTransitionState: SituationTransitionState? {
        switch self {
        case .situationTransition(let state, _, _): state
        case .advantage: .improved
        case .reset: .stalled
        case .worsenedSituation: .worsened
        case .cleanShot, .forcedShot, .continuation, .catchDenied, .passStolen, .turnover, .shotClockViolation: nil
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try container.decode(TacticalResultKind.self, forKey: .kind)
        let descriptor = TacticalResultDescriptor(
            kind: kind,
            shotType: try container.decodeIfPresent(ShotType.self, forKey: .shotType),
            shotQuality: try container.decodeIfPresent(ShotQuality.self, forKey: .shotQuality),
            advantageLevel: try container.decodeIfPresent(AdvantageLevel.self, forKey: .advantageLevel),
            transitionState: try container.decodeIfPresent(SituationTransitionState.self, forKey: .transitionState),
            nextSituationID: try container.decodeIfPresent(SituationID.self, forKey: .nextSituationID),
            defensivePatternID: try container.decodeIfPresent(DefensivePatternID.self, forKey: .defensivePatternID),
            turnoverReason: try container.decodeIfPresent(TurnoverReason.self, forKey: .turnoverReason)
        )
        self = try descriptor.materialize()
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .cleanShot(let type, let quality):
            try container.encode(TacticalResultKind.cleanShot, forKey: .kind)
            try container.encode(type, forKey: .shotType)
            try container.encode(quality, forKey: .shotQuality)
        case .forcedShot(let type, let quality):
            try container.encode(TacticalResultKind.forcedShot, forKey: .kind)
            try container.encode(type, forKey: .shotType)
            try container.encode(quality, forKey: .shotQuality)
        case .advantage(let level, let situationID):
            try container.encode(TacticalResultKind.advantage, forKey: .kind)
            try container.encode(level, forKey: .advantageLevel)
            try container.encode(situationID, forKey: .nextSituationID)
        case .situationTransition(let state, let patternID, let situationID):
            try container.encode(TacticalResultKind.situationTransition, forKey: .kind)
            try container.encode(state, forKey: .transitionState)
            try container.encode(patternID, forKey: .defensivePatternID)
            try container.encode(situationID, forKey: .nextSituationID)
        case .continuation(let situationID):
            try container.encode(TacticalResultKind.continuation, forKey: .kind)
            try container.encode(situationID, forKey: .nextSituationID)
        case .worsenedSituation(let patternID, let situationID):
            try container.encode(TacticalResultKind.worsenedSituation, forKey: .kind)
            try container.encode(patternID, forKey: .defensivePatternID)
            try container.encode(situationID, forKey: .nextSituationID)
        case .reset(let situationID):
            try container.encode(TacticalResultKind.reset, forKey: .kind)
            try container.encode(situationID, forKey: .nextSituationID)
        case .catchDenied:
            try container.encode(TacticalResultKind.catchDenied, forKey: .kind)
        case .passStolen:
            try container.encode(TacticalResultKind.passStolen, forKey: .kind)
        case .turnover(let reason):
            try container.encode(TacticalResultKind.turnover, forKey: .kind)
            try container.encode(reason, forKey: .turnoverReason)
        case .shotClockViolation:
            try container.encode(TacticalResultKind.shotClockViolation, forKey: .kind)
        }
    }
}

struct CardEvaluation: Codable, Equatable, Sendable {
    let cardID: TacticalCardID
    let contextualRank: Int
    let stars: Int
    let result: TacticalResult
    let actionDuration: TimeInterval
    let nextSituationID: SituationID?
    let explanationFactIDs: [ExplanationFactID]
}

struct SituationOverride: Codable, Equatable, Sendable {
    let situationID: SituationID
    let cardID: TacticalCardID
    let defensePatternID: DefensivePatternID?
    let difficulty: Difficulty?
    let forcedEvaluation: CardEvaluation
    let rationale: String
}

struct DefensePrediction: Codable, Equatable, Sendable {
    let predictedActionID: TacticalCardID
    let confidence: Double
    let rationaleTags: [String]
}

struct TacticalEvaluationContext: Sendable {
    let situation: SituationDefinition
    let card: TacticalCardDefinition
    let defense: DefensivePatternDefinition
    let defensePrediction: DefensePrediction
    let difficulty: Difficulty
    let remainingClock: TimeInterval
    let actionHistory: [ResolvedAction]
}

struct PlayerAnimationState: Codable, Equatable, Sendable {
    let action: PlayerAction
    let facing: FacingDirection
    let ballHand: BallHand?
    let intensity: ActionIntensity
    let loops: Bool
}

struct TimelineEvent: Codable, Equatable, Sendable, Identifiable {
    let id: String
    let actorID: String
    let pathType: MovementPathType
    let startOffset: TimeInterval
    let duration: TimeInterval
    let animation: PlayerAnimationState
}

struct MovementTimeline: Codable, Equatable, Sendable, Identifiable {
    let id: MovementSequenceID
    let duration: TimeInterval
    let events: [TimelineEvent]
}

struct GlossaryEntry: Codable, Equatable, Sendable, Identifiable {
    let id: GlossaryEntryID
    let displayNameJP: String
    let displayNameEN: String
    let category: GlossaryCategory
    let shortDefinitionJP: String
    let detailedDefinitionJP: String
    let relatedEntryIDs: [GlossaryEntryID]
    let linkedOffenseCardIDs: [TacticalCardID]
    let linkedDefensePatternIDs: [DefensivePatternID]
    let animationID: MovementSequenceID?
}
