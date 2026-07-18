import Foundation

struct NormalizedCourtPoint: Hashable, Sendable {
    let x: CGFloat
    let y: CGFloat

    init(x: CGFloat, y: CGFloat) {
        self.x = min(max(x, 0), 1)
        self.y = min(max(y, 0), 1)
    }
}

enum CourtTeam: Hashable, Sendable {
    case offense
    case defense
}

enum CourtFacingDirection: Hashable, Sendable {
    case up
    case down
    case left
    case right
    case upperLeft
    case upperRight
    case lowerLeft
    case lowerRight
}

enum CourtBallState: Hashable, Sendable {
    case attached
    case dribbling
    case passing
    case shooting
    case loose
}

enum CourtSpotlightTarget: Hashable, Sendable {
    case kanny
    case ballHandler
    case both
}

struct CourtPlayerPresentation: Hashable, Sendable, Identifiable {
    let id: String
    let displayName: String
    let roleLabel: String
    let position: NormalizedCourtPoint
    let team: CourtTeam
    let facing: CourtFacingDirection
    let isKanny: Bool
    let isBallHandler: Bool

    init(
        id: String,
        displayName: String,
        roleLabel: String,
        position: NormalizedCourtPoint,
        team: CourtTeam,
        facing: CourtFacingDirection = .up,
        isKanny: Bool = false,
        isBallHandler: Bool = false
    ) {
        self.id = id
        self.displayName = displayName
        self.roleLabel = roleLabel
        self.position = position
        self.team = team
        self.facing = facing
        self.isKanny = isKanny
        self.isBallHandler = isBallHandler
    }
}

struct CourtBallPresentation: Hashable, Sendable {
    let position: NormalizedCourtPoint
    let state: CourtBallState
    let ownerID: String?

    init(position: NormalizedCourtPoint, state: CourtBallState, ownerID: String? = nil) {
        self.position = position
        self.state = state
        self.ownerID = ownerID
    }
}

struct CourtMovementPathPresentation: Hashable, Sendable, Identifiable {
    let id: String
    let points: [NormalizedCourtPoint]
    let label: String
    let isDefensive: Bool

    init(id: String, points: [NormalizedCourtPoint], label: String, isDefensive: Bool = false) {
        self.id = id
        self.points = points
        self.label = label
        self.isDefensive = isDefensive
    }
}

struct TacticalOverlayOptions: Hashable, Sendable {
    var showsDefenderOrientation: Bool
    var showsPassingLanes: Bool
    var showsProtectedSpace: Bool
    var showsScreenLocations: Bool

    static let none = TacticalOverlayOptions(
        showsDefenderOrientation: false,
        showsPassingLanes: false,
        showsProtectedSpace: false,
        showsScreenLocations: false
    )
}

struct CourtSceneState: Hashable, Sendable {
    let players: [CourtPlayerPresentation]
    let ball: CourtBallPresentation
    let movementPaths: [CourtMovementPathPresentation]
    let overlayOptions: TacticalOverlayOptions
    let actionLabel: String?
    let spotlightTarget: CourtSpotlightTarget?

    init(
        players: [CourtPlayerPresentation],
        ball: CourtBallPresentation,
        movementPaths: [CourtMovementPathPresentation] = [],
        overlayOptions: TacticalOverlayOptions = .none,
        actionLabel: String? = nil,
        spotlightTarget: CourtSpotlightTarget? = nil
    ) {
        self.players = players
        self.ball = ball
        self.movementPaths = movementPaths
        self.overlayOptions = overlayOptions
        self.actionLabel = actionLabel
        self.spotlightTarget = spotlightTarget
    }

    static let preview = CourtSceneState(
        players: [
            CourtPlayerPresentation(id: "kanny", displayName: "KANNY", roleLabel: "シューター", position: .init(x: 0.31, y: 0.61), team: .offense, facing: .upperRight, isKanny: true),
            CourtPlayerPresentation(id: "offense-1", displayName: "P1", roleLabel: "ボール", position: .init(x: 0.50, y: 0.25), team: .offense, facing: .up, isBallHandler: true),
            CourtPlayerPresentation(id: "offense-2", displayName: "P2", roleLabel: "スクリーン", position: .init(x: 0.37, y: 0.49), team: .offense, facing: .right),
            CourtPlayerPresentation(id: "offense-3", displayName: "P3", roleLabel: "スペーサー", position: .init(x: 0.78, y: 0.56), team: .offense, facing: .upperLeft),
            CourtPlayerPresentation(id: "offense-4", displayName: "P4", roleLabel: "コーナー", position: .init(x: 0.80, y: 0.18), team: .offense, facing: .upperLeft),
            CourtPlayerPresentation(id: "defense-1", displayName: "D1", roleLabel: "トップロック", position: .init(x: 0.27, y: 0.68), team: .defense, facing: .lowerRight),
            CourtPlayerPresentation(id: "defense-2", displayName: "D2", roleLabel: "オンボール", position: .init(x: 0.52, y: 0.32), team: .defense, facing: .down),
            CourtPlayerPresentation(id: "defense-3", displayName: "D3", roleLabel: "ヘルプ", position: .init(x: 0.60, y: 0.65), team: .defense, facing: .left),
            CourtPlayerPresentation(id: "defense-4", displayName: "D4", roleLabel: "ローマン", position: .init(x: 0.66, y: 0.42), team: .defense, facing: .lowerLeft),
            CourtPlayerPresentation(id: "defense-5", displayName: "D5", roleLabel: "コーナー", position: .init(x: 0.81, y: 0.25), team: .defense, facing: .lowerLeft)
        ],
        ball: CourtBallPresentation(position: .init(x: 0.53, y: 0.28), state: .dribbling, ownerID: "offense-1")
    )
}

extension CourtSceneState {
    func highlighting(_ target: CourtSpotlightTarget?) -> CourtSceneState {
        CourtSceneState(
            players: players,
            ball: ball,
            movementPaths: movementPaths,
            overlayOptions: overlayOptions,
            actionLabel: actionLabel,
            spotlightTarget: target
        )
    }
}
