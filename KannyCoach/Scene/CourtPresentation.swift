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

/// The outcome event is deliberately separate from the tactical state so the
/// SpriteKit scene can play a made shot once without changing the simulation.
enum MadeThreeVariant: CaseIterable, Hashable, Sendable {
    case quickRelease
    case sideStep
    case highArc

    static func forPossession(_ possessionNumber: Int) -> MadeThreeVariant {
        let index = max(possessionNumber - 1, 0) % Self.allCases.count
        return Self.allCases[index]
    }
}

struct MadeThreeAnimation: Hashable, Sendable {
    let id: UUID
    let shooterID: String
    let variant: MadeThreeVariant
}

/// Controls how much identity information is rendered directly on the court.
enum CourtPlayerLabelMode: Hashable, Sendable {
    case hidden
    case identity
    case detailed
}

/// A short directional tail connects a detached callout to its player without
/// drawing a line across the entire court through unrelated positions.
struct CourtLabelConnectorGeometry {
    let start: CGPoint
    let end: CGPoint
}

/// A concrete label anchor selected by the court renderer after it sees every
/// player. Keeping it separate from the player coordinates prevents crowded
/// paint matchups from obscuring identities or roles.
enum CourtPlayerLabelPlacement: Hashable, Sendable, CaseIterable {
    case above
    case below
    case left
    case right
    case upperLeft
    case upperRight
    case lowerLeft
    case lowerRight
    case farHighAbove
    case farWideUpperLeft
    case farWideUpperRight
    case farWideLeft
    case farWideRight
    case farAbove
    case farBelow
    case farLeft
    case farRight
    case farUpperLeft
    case farUpperRight
    case farLowerLeft
    case farLowerRight

    var isDetached: Bool {
        switch self {
        case .farHighAbove, .farWideUpperLeft, .farWideUpperRight, .farWideLeft, .farWideRight,
             .farAbove, .farBelow, .farLeft, .farRight,
             .farUpperLeft, .farUpperRight, .farLowerLeft, .farLowerRight:
            true
        case .above, .below, .left, .right,
             .upperLeft, .upperRight, .lowerLeft, .lowerRight:
            false
        }
    }
}

struct CourtLabelPlateMetrics {
    let nameSize: CGSize
    let roleSize: CGSize
}

enum CourtLabelLayout {
    static let offenseNameY: CGFloat = -25
    static let offenseRoleY: CGFloat = -42
    static let defenseNameY: CGFloat = 76
    static let defenseRoleY: CGFloat = 58

    private static let primaryNamePlateSize = CGSize(width: 100, height: 24)
    private static let primaryRolePlateSize = CGSize(width: 88, height: 22)
    private static let defenderNamePlateSize = CGSize(width: 50, height: 22)
    private static let defenderRolePlateSize = CGSize(width: 104, height: 20)
    private static let offenseNamePlateSize = CGSize(width: 48, height: 22)
    private static let offenseRolePlateSize = CGSize(width: 84, height: 20)
    private static let detachedConnectorTailLength: CGFloat = 22

    static func positions(
        for placement: CourtPlayerLabelPlacement
    ) -> (name: CGPoint, role: CGPoint) {
        switch placement {
        case .above:
            (CGPoint(x: 0, y: defenseNameY), CGPoint(x: 0, y: defenseRoleY))
        case .below:
            (CGPoint(x: 0, y: offenseNameY), CGPoint(x: 0, y: offenseRoleY))
        case .left:
            (CGPoint(x: -78, y: 18), CGPoint(x: -78, y: 0))
        case .right:
            (CGPoint(x: 78, y: 18), CGPoint(x: 78, y: 0))
        case .upperLeft:
            (CGPoint(x: -78, y: 56), CGPoint(x: -78, y: 38))
        case .upperRight:
            (CGPoint(x: 78, y: 56), CGPoint(x: 78, y: 38))
        case .lowerLeft:
            (CGPoint(x: -78, y: -22), CGPoint(x: -78, y: -40))
        case .lowerRight:
            (CGPoint(x: 78, y: -22), CGPoint(x: 78, y: -40))
        case .farHighAbove:
            (CGPoint(x: 0, y: 180), CGPoint(x: 0, y: 156))
        case .farWideUpperLeft:
            (CGPoint(x: -210, y: 104), CGPoint(x: -210, y: 80))
        case .farWideUpperRight:
            (CGPoint(x: 210, y: 104), CGPoint(x: 210, y: 80))
        case .farWideLeft:
            (CGPoint(x: -210, y: 18), CGPoint(x: -210, y: 0))
        case .farWideRight:
            (CGPoint(x: 210, y: 18), CGPoint(x: 210, y: 0))
        case .farAbove:
            (CGPoint(x: 0, y: 132), CGPoint(x: 0, y: 108))
        case .farBelow:
            (CGPoint(x: 0, y: -68), CGPoint(x: 0, y: -92))
        case .farLeft:
            (CGPoint(x: -142, y: 18), CGPoint(x: -142, y: 0))
        case .farRight:
            (CGPoint(x: 142, y: 18), CGPoint(x: 142, y: 0))
        case .farUpperLeft:
            (CGPoint(x: -142, y: 104), CGPoint(x: -142, y: 80))
        case .farUpperRight:
            (CGPoint(x: 142, y: 104), CGPoint(x: 142, y: 80))
        case .farLowerLeft:
            (CGPoint(x: -142, y: -60), CGPoint(x: -142, y: -84))
        case .farLowerRight:
            (CGPoint(x: 142, y: -60), CGPoint(x: 142, y: -84))
        }
    }

    static func plateMetrics(for player: CourtPlayerPresentation) -> CourtLabelPlateMetrics {
        if player.isKanny || player.isBallHandler {
            return CourtLabelPlateMetrics(
                nameSize: primaryNamePlateSize,
                roleSize: primaryRolePlateSize
            )
        }
        if player.team == .defense {
            return CourtLabelPlateMetrics(
                nameSize: defenderNamePlateSize,
                roleSize: defenderRolePlateSize
            )
        }
        return CourtLabelPlateMetrics(
            nameSize: offenseNamePlateSize,
            roleSize: offenseRolePlateSize
        )
    }

    static func plateFrames(
        for player: CourtPlayerPresentation,
        placement: CourtPlayerLabelPlacement,
        at position: CGPoint,
        scale: CGFloat,
        labelMode: CourtPlayerLabelMode
    ) -> CourtLabelPlateFrames {
        let offsets = positions(for: placement)
        let metrics = plateMetrics(for: player)
        let nameCenter = CGPoint(
            x: position.x + offsets.name.x * scale,
            y: position.y + offsets.name.y * scale
        )
        let roleCenter = CGPoint(
            x: position.x + offsets.role.x * scale,
            y: position.y + offsets.role.y * scale
        )
        return CourtLabelPlateFrames(
            name: frame(center: nameCenter, size: metrics.nameSize, scale: scale),
            role: labelMode == .detailed
                ? frame(center: roleCenter, size: metrics.roleSize, scale: scale)
                : nil
        )
    }

    static func detachedConnector(
        for player: CourtPlayerPresentation,
        placement: CourtPlayerLabelPlacement,
        at position: CGPoint,
        scale: CGFloat
    ) -> CourtLabelConnectorGeometry? {
        guard placement.isDetached else { return nil }

        let nameFrame = plateFrames(
            for: player,
            placement: placement,
            at: position,
            scale: scale,
            labelMode: .identity
        ).name
        let labelCenter = CGPoint(x: nameFrame.midX, y: nameFrame.midY)
        let delta = CGPoint(x: position.x - labelCenter.x, y: position.y - labelCenter.y)
        let distance = hypot(delta.x, delta.y)
        guard distance > 0 else { return nil }

        let direction = CGPoint(x: delta.x / distance, y: delta.y / distance)
        let halfWidth = nameFrame.width / 2
        let halfHeight = nameFrame.height / 2
        let edgeDistance = 1 / max(
            abs(direction.x) / halfWidth,
            abs(direction.y) / halfHeight
        )
        let tailLength = min(detachedConnectorTailLength * scale, distance - edgeDistance)
        guard tailLength > 0 else { return nil }

        let start = CGPoint(
            x: labelCenter.x + direction.x * edgeDistance,
            y: labelCenter.y + direction.y * edgeDistance
        )
        return CourtLabelConnectorGeometry(
            start: start,
            end: CGPoint(
                x: start.x + direction.x * tailLength,
                y: start.y + direction.y * tailLength
            )
        )
    }

    private static func frame(center: CGPoint, size: CGSize, scale: CGFloat) -> CGRect {
        let scaledSize = CGSize(width: size.width * scale, height: size.height * scale)
        return CGRect(
            x: center.x - scaledSize.width / 2,
            y: center.y - scaledSize.height / 2,
            width: scaledSize.width,
            height: scaledSize.height
        )
    }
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
    let playerLabelMode: CourtPlayerLabelMode
    let dimsNonSpotlightPlayers: Bool
    let madeThreeAnimation: MadeThreeAnimation?

    init(
        players: [CourtPlayerPresentation],
        ball: CourtBallPresentation,
        movementPaths: [CourtMovementPathPresentation] = [],
        overlayOptions: TacticalOverlayOptions = .none,
        actionLabel: String? = nil,
        spotlightTarget: CourtSpotlightTarget? = nil,
        playerLabelMode: CourtPlayerLabelMode = .hidden,
        dimsNonSpotlightPlayers: Bool = false,
        madeThreeAnimation: MadeThreeAnimation? = nil
    ) {
        self.players = players
        self.ball = ball
        self.movementPaths = movementPaths
        self.overlayOptions = overlayOptions
        self.actionLabel = actionLabel
        self.spotlightTarget = spotlightTarget
        self.playerLabelMode = playerLabelMode
        self.dimsNonSpotlightPlayers = dimsNonSpotlightPlayers
        self.madeThreeAnimation = madeThreeAnimation
    }

    static let empty = CourtSceneState(
        players: [],
        ball: CourtBallPresentation(
            position: .init(x: 0.5, y: 0.5),
            state: .attached
        )
    )

}

extension CourtSceneState {
    func movingKanny(to position: NormalizedCourtPoint) -> CourtSceneState {
        let movedPlayers = players.map { player in
            guard player.isKanny else { return player }
            return CourtPlayerPresentation(
                id: player.id,
                displayName: player.displayName,
                roleLabel: player.roleLabel,
                position: position,
                team: player.team,
                facing: player.facing,
                isKanny: player.isKanny,
                isBallHandler: player.isBallHandler
            )
        }
        return CourtSceneState(
            players: movedPlayers,
            ball: ball,
            movementPaths: movementPaths,
            overlayOptions: overlayOptions,
            actionLabel: actionLabel,
            spotlightTarget: spotlightTarget,
            playerLabelMode: playerLabelMode,
            dimsNonSpotlightPlayers: dimsNonSpotlightPlayers,
            madeThreeAnimation: madeThreeAnimation
        )
    }

    func withPlayerLabelMode(_ mode: CourtPlayerLabelMode) -> CourtSceneState {
        CourtSceneState(
            players: players,
            ball: ball,
            movementPaths: movementPaths,
            overlayOptions: overlayOptions,
            actionLabel: actionLabel,
            spotlightTarget: spotlightTarget,
            playerLabelMode: mode,
            dimsNonSpotlightPlayers: dimsNonSpotlightPlayers,
            madeThreeAnimation: madeThreeAnimation
        )
    }

    func highlighting(_ target: CourtSpotlightTarget?) -> CourtSceneState {
        CourtSceneState(
            players: players,
            ball: ball,
            movementPaths: movementPaths,
            overlayOptions: overlayOptions,
            actionLabel: actionLabel,
            spotlightTarget: target,
            playerLabelMode: playerLabelMode,
            dimsNonSpotlightPlayers: target != nil,
            madeThreeAnimation: madeThreeAnimation
        )
    }

    func withMadeThreeAnimation(_ animation: MadeThreeAnimation) -> CourtSceneState {
        CourtSceneState(
            players: players,
            ball: ball,
            movementPaths: movementPaths,
            overlayOptions: overlayOptions,
            actionLabel: actionLabel,
            spotlightTarget: spotlightTarget,
            playerLabelMode: playerLabelMode,
            dimsNonSpotlightPlayers: dimsNonSpotlightPlayers,
            madeThreeAnimation: animation
        )
    }
}
