import Foundation

/// Shared tactical geometry for both content validation and SpriteKit rendering.
/// The authored court diagram is the only source of player placement truth.
enum CourtLayout {
    static let basketTarget = CourtPlanPoint(x: 0.50, y: 0.85)

    static let minimumPlayerSeparation: CGFloat = 0.075
    static let minimumMatchupSeparation: CGFloat = 0.040
    static let rimProtectionMinimumCourtY: CGFloat = 0.54
    static let rimProtectionMaximumBasketDistance: CGFloat = 0.27

    // This is a conservative footprint polygon calibrated to
    // court-topdown-arena-v2. The top edge is deliberately below the painted
    // baseline so a full player sprite cannot overlap the basket support.
    private static let playableFloorFootprint = [
        CourtPlanPoint(x: 0.045, y: 0.105),
        CourtPlanPoint(x: 0.955, y: 0.105),
        CourtPlanPoint(x: 0.955, y: 0.358),
        CourtPlanPoint(x: 0.810, y: 0.650),
        CourtPlanPoint(x: 0.190, y: 0.650),
        CourtPlanPoint(x: 0.045, y: 0.358)
    ]

    static func point(for spot: TacticalSpot) -> CourtPlanPoint {
        switch spot {
        case .top: CourtPlanPoint(x: 0.50, y: 0.20)
        case .leftSlot: CourtPlanPoint(x: 0.34, y: 0.34)
        case .rightSlot: CourtPlanPoint(x: 0.66, y: 0.34)
        case .leftWing: CourtPlanPoint(x: 0.20, y: 0.48)
        case .rightWing: CourtPlanPoint(x: 0.80, y: 0.48)
        case .leftCorner: CourtPlanPoint(x: 0.13, y: 0.12)
        case .rightCorner: CourtPlanPoint(x: 0.87, y: 0.12)
        case .leftBlock: CourtPlanPoint(x: 0.38, y: 0.60)
        case .rightBlock: CourtPlanPoint(x: 0.62, y: 0.60)
        case .leftDunker: CourtPlanPoint(x: 0.42, y: 0.61)
        case .rightDunker: CourtPlanPoint(x: 0.58, y: 0.61)
        case .restrictedArea: CourtPlanPoint(x: 0.50, y: 0.63)
        case .nail: CourtPlanPoint(x: 0.50, y: 0.56)
        case .leftElbow: CourtPlanPoint(x: 0.38, y: 0.57)
        case .rightElbow: CourtPlanPoint(x: 0.62, y: 0.57)
        case .leftScreenPoint: CourtPlanPoint(x: 0.37, y: 0.44)
        case .rightScreenPoint: CourtPlanPoint(x: 0.63, y: 0.44)
        }
    }

    static func displayPoint(for spot: TacticalSpot) -> NormalizedCourtPoint {
        displayPoint(from: point(for: spot))
    }

    static func displayPoint(from point: CourtPlanPoint) -> NormalizedCourtPoint {
        NormalizedCourtPoint(x: point.x, y: point.y)
    }

    /// Lower y values are nearer to the viewer in this half-court projection.
    /// Higher z positions therefore draw the near player in front of the far one.
    static func depth(for point: NormalizedCourtPoint) -> CGFloat {
        (1 - point.y) * 1_000
    }

    static func playerScale(for point: NormalizedCourtPoint) -> CGFloat {
        0.92 + (1 - point.y) * 0.16
    }

    static func isPlayableFloor(_ point: CourtPlanPoint) -> Bool {
        isInsidePolygon(point, polygon: playableFloorFootprint)
    }

    static func isRimProtectionPosition(_ point: CourtPlanPoint) -> Bool {
        isPlayableFloor(point)
            && point.y >= rimProtectionMinimumCourtY
            && point.distance(to: basketTarget) <= rimProtectionMaximumBasketDistance
    }

    static func facing(
        from defenderPosition: CourtPlanPoint,
        toward targetPosition: CourtPlanPoint
    ) -> CourtFacingDirection {
        let horizontal = targetPosition.x - defenderPosition.x
        let vertical = targetPosition.y - defenderPosition.y
        let horizontalMagnitude = abs(horizontal)
        let verticalMagnitude = abs(vertical)

        guard horizontalMagnitude > .leastNonzeroMagnitude || verticalMagnitude > .leastNonzeroMagnitude else {
            return .up
        }

        if horizontalMagnitude > verticalMagnitude * 1.6 {
            return horizontal >= 0 ? .right : .left
        }
        if verticalMagnitude > horizontalMagnitude * 1.6 {
            return vertical >= 0 ? .up : .down
        }
        switch (horizontal >= 0, vertical >= 0) {
        case (true, true): return .upperRight
        case (false, true): return .upperLeft
        case (true, false): return .lowerRight
        case (false, false): return .lowerLeft
        }
    }

    static func maximumCoverageDistance(for coverageKind: DefensiveCoverageKind) -> CGFloat {
        switch coverageKind {
        case .man: 0.16
        case .help: 0.26
        case .doubleTeam: 0.18
        case .rimProtection: 0.24
        }
    }

    private static func isInsidePolygon(
        _ point: CourtPlanPoint,
        polygon: [CourtPlanPoint]
    ) -> Bool {
        guard polygon.count >= 3 else { return false }

        var isInside = false
        var previous = polygon[polygon.count - 1]
        for current in polygon {
            let intersects = (current.y > point.y) != (previous.y > point.y)
                && point.x < (previous.x - current.x) * (point.y - current.y)
                    / (previous.y - current.y) + current.x
            if intersects {
                isInside.toggle()
            }
            previous = current
        }
        return isInside
    }
}
