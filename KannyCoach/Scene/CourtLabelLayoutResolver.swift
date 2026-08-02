import Foundation

/// Shared scene geometry. Rendering, label safety checks, and tests must map
/// normalized court coordinates through this one viewport definition.
enum CourtSceneGeometry {
    static let courtTopInset: CGFloat = 28
    static let courtLeadingInset: CGFloat = 36
    static let courtBottomInset: CGFloat = 42
    static let courtTrailingInset: CGFloat = 36

    static func playableCourtRect(in sceneSize: CGSize) -> CGRect {
        CGRect(
            x: courtLeadingInset,
            y: courtBottomInset,
            width: max(sceneSize.width - courtLeadingInset - courtTrailingInset, 1),
            height: max(sceneSize.height - courtTopInset - courtBottomInset, 1)
        )
    }

    static func point(
        for point: NormalizedCourtPoint,
        in sceneSize: CGSize
    ) -> CGPoint {
        let court = playableCourtRect(in: sceneSize)
        return CGPoint(
            x: court.minX + court.width * point.x,
            y: court.minY + court.height * point.y
        )
    }
}

/// A scene-space rectangle expressed independently of a particular device
/// resolution. Its y-axis follows SpriteKit: zero is the bottom edge.
struct NormalizedSceneRect: Hashable, Sendable {
    let x: CGFloat
    let y: CGFloat
    let width: CGFloat
    let height: CGFloat

    init(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    init(viewRect: CGRect, in viewportSize: CGSize) {
        let width = max(viewportSize.width, 1)
        let height = max(viewportSize.height, 1)
        self.init(
            x: viewRect.minX / width,
            y: (height - viewRect.maxY) / height,
            width: viewRect.width / width,
            height: viewRect.height / height
        )
    }

    func rect(in sceneSize: CGSize) -> CGRect {
        CGRect(
            x: x * sceneSize.width,
            y: y * sceneSize.height,
            width: width * sceneSize.width,
            height: height * sceneSize.height
        )
    }
}

struct CourtLabelExclusionZone: Hashable, Sendable, Identifiable {
    let id: String
    let rect: NormalizedSceneRect
}

struct CourtLabelPlateFrames {
    let name: CGRect
    let role: CGRect?

    var all: [CGRect] { [name] + (role.map { [$0] } ?? []) }
}

struct CourtLabelGeometry {
    let placement: CourtPlayerLabelPlacement
    let frames: CourtLabelPlateFrames
    let connector: CourtLabelConnectorGeometry?
}

enum CourtLabelLayoutIssue: Hashable, Sendable {
    case duplicatePlayerID(String)
    case noLegalPlacement(String)
    case noCollisionFreeLayout
    case searchBudgetExceeded
    case labelOutsideSafeArea(String)
    case labelOverlapsExclusion(String, String)
    case labelOverlapsPlayer(String, String)
    case labelsOverlap(String, String)
    case connectorOverlapsExclusion(String, String)
    case connectorOverlapsPlayer(String, String)
    case connectorOverlapsLabel(String, String)
    case connectorsOverlap(String, String)
}

struct CourtLabelLayoutResult {
    let geometries: [String: CourtLabelGeometry]
    let issues: [CourtLabelLayoutIssue]

    var isValid: Bool { issues.isEmpty }
}

/// Metrics shared by SpriteKit and the label solver. They deliberately use the
/// full asset bounds so a label is never approved in a transparent-looking gap
/// that becomes occupied when artwork is updated.
enum CourtPlayerRenderMetrics {
    private static let spriteAnchorY: CGFloat = 0.12
    private static let kannyAspectRatio: CGFloat = 1_145 / 1_374
    private static let squareAspectRatio: CGFloat = 1
    private static let kannyHeight: CGFloat = 68
    private static let ballHandlerHeight: CGFloat = 56
    private static let receiverHeight: CGFloat = 56
    private static let defenderHeight: CGFloat = 52

    static func spriteSize(for player: CourtPlayerPresentation) -> CGSize {
        let height: CGFloat
        let aspectRatio: CGFloat
        if player.isKanny {
            height = kannyHeight
            aspectRatio = kannyAspectRatio
        } else if player.team == .defense {
            height = defenderHeight
            aspectRatio = squareAspectRatio
        } else if player.isBallHandler {
            height = ballHandlerHeight
            aspectRatio = squareAspectRatio
        } else {
            height = receiverHeight
            aspectRatio = kannyAspectRatio
        }
        return CGSize(width: height * aspectRatio, height: height)
    }

    static func spriteFrame(
        for player: CourtPlayerPresentation,
        at point: CGPoint,
        scale: CGFloat
    ) -> CGRect {
        let size = spriteSize(for: player)
        let scaledSize = CGSize(width: size.width * scale, height: size.height * scale)
        return CGRect(
            x: point.x - scaledSize.width / 2,
            y: point.y - scaledSize.height * spriteAnchorY,
            width: scaledSize.width,
            height: scaledSize.height
        )
    }
}

/// Produces only a collision-free label layout. A bad pattern must be caught
/// by the test suite instead of silently rendering the least-bad overlap.
enum CourtLabelLayoutResolver {
    private static let safeEdgeInset = CGSize(width: 10, height: 12)
    private static let collisionClearance: CGFloat = 3
    private static let maximumSearchNodes = 240_000

    static func resolve(
        players: [CourtPlayerPresentation],
        sceneSize: CGSize,
        exclusionZones: [CourtLabelExclusionZone] = [],
        labelMode: CourtPlayerLabelMode = .identity
    ) -> CourtLabelLayoutResult {
        let duplicateIDs = duplicatePlayerIDs(in: players)
        guard duplicateIDs.isEmpty else {
            return CourtLabelLayoutResult(
                geometries: [:],
                issues: duplicateIDs.map(CourtLabelLayoutIssue.duplicatePlayerID)
            )
        }

        let safeBounds = CourtSceneGeometry.playableCourtRect(in: sceneSize)
            .insetBy(dx: safeEdgeInset.width, dy: safeEdgeInset.height)
        let orderedPlayers = players.sorted(by: labelOrder)
        let playerFrames = Dictionary(uniqueKeysWithValues: orderedPlayers.map { player in
            let point = CourtSceneGeometry.point(for: player.position, in: sceneSize)
            return (
                player.id,
                CourtPlayerRenderMetrics.spriteFrame(
                    for: player,
                    at: point,
                    scale: CourtLayout.playerScale(for: player.position)
                )
            )
        })
        let exclusions = exclusionZones.map {
            ResolvedExclusionZone(id: $0.id, rect: $0.rect.rect(in: sceneSize))
        }
        let candidatesByPlayerID = Dictionary(uniqueKeysWithValues: orderedPlayers.map { player in
            let point = CourtSceneGeometry.point(for: player.position, in: sceneSize)
            let scale = CourtLayout.playerScale(for: player.position)
            let candidates = candidatePlacements(for: player).map { placement in
                let frames = CourtLabelLayout.plateFrames(
                    for: player,
                    placement: placement,
                    at: point,
                    scale: scale,
                    labelMode: labelMode
                )
                return CourtLabelGeometry(
                    placement: placement,
                    frames: frames,
                    connector: CourtLabelLayout.detachedConnector(
                        for: player,
                        placement: placement,
                        at: point,
                        scale: scale
                    )
                )
            }
            return (player.id, candidates)
        })

        var exploredNodes = 0
        switch solve(
            remainingPlayers: orderedPlayers,
            candidatesByPlayerID: candidatesByPlayerID,
            playerFrames: playerFrames,
            safeBounds: safeBounds,
            exclusions: exclusions,
            placed: [:],
            exploredNodes: &exploredNodes
        ) {
        case let .solution(geometries):
            let issues = audit(
                players: orderedPlayers,
                geometries: geometries,
                playerFrames: playerFrames,
                safeBounds: safeBounds,
                exclusions: exclusions
            )
            return CourtLabelLayoutResult(geometries: geometries, issues: issues)

        case .searchBudgetExceeded:
            return CourtLabelLayoutResult(
                geometries: [:],
                issues: [.searchBudgetExceeded]
            )

        case .noSolution:
            let locallyBlockedPlayer = orderedPlayers.first { player in
                guard let candidates = candidatesByPlayerID[player.id] else { return true }
                return candidates.allSatisfy {
                    !isLegal(
                        $0,
                        for: player.id,
                        safeBounds: safeBounds,
                        playerFrames: playerFrames,
                        exclusions: exclusions,
                        placed: [:]
                    )
                }
            }
            return CourtLabelLayoutResult(
                geometries: [:],
                issues: locallyBlockedPlayer
                    .map { [.noLegalPlacement($0.id)] }
                    ?? [.noCollisionFreeLayout]
            )
        }
    }

    private enum SearchResult {
        case solution([String: CourtLabelGeometry])
        case noSolution
        case searchBudgetExceeded
    }

    private static func solve(
        remainingPlayers: [CourtPlayerPresentation],
        candidatesByPlayerID: [String: [CourtLabelGeometry]],
        playerFrames: [String: CGRect],
        safeBounds: CGRect,
        exclusions: [ResolvedExclusionZone],
        placed: [String: CourtLabelGeometry],
        exploredNodes: inout Int
    ) -> SearchResult {
        guard exploredNodes < maximumSearchNodes else { return .searchBudgetExceeded }
        guard !remainingPlayers.isEmpty else { return .solution(placed) }

        // Select the most constrained remaining player first. This avoids a
        // visually preferred early label consuming the only safe callout slot
        // for a tightly marked player.
        let candidateSets = remainingPlayers.map { player in
            (
                player,
                (candidatesByPlayerID[player.id] ?? []).filter {
                    isLegal(
                        $0,
                        for: player.id,
                        safeBounds: safeBounds,
                        playerFrames: playerFrames,
                        exclusions: exclusions,
                        placed: placed
                    )
                }
            )
        }
        guard let selection = candidateSets.min(by: { lhs, rhs in
            if lhs.1.count != rhs.1.count {
                return lhs.1.count < rhs.1.count
            }
            return labelOrder(lhs.0, rhs.0)
        }) else {
            return .noSolution
        }
        guard !selection.1.isEmpty else { return .noSolution }

        let player = selection.0
        let candidates = selection.1
        let nextRemainingPlayers = remainingPlayers.filter { $0.id != player.id }
        for candidate in candidates {
            exploredNodes += 1

            var nextPlaced = placed
            nextPlaced[player.id] = candidate
            switch solve(
                remainingPlayers: nextRemainingPlayers,
                candidatesByPlayerID: candidatesByPlayerID,
                playerFrames: playerFrames,
                safeBounds: safeBounds,
                exclusions: exclusions,
                placed: nextPlaced,
                exploredNodes: &exploredNodes
            ) {
            case let .solution(solution):
                return .solution(solution)
            case .searchBudgetExceeded:
                return .searchBudgetExceeded
            case .noSolution:
                continue
            }
        }
        return .noSolution
    }

    private static func isLegal(
        _ geometry: CourtLabelGeometry,
        for playerID: String,
        safeBounds: CGRect,
        playerFrames: [String: CGRect],
        exclusions: [ResolvedExclusionZone],
        placed: [String: CourtLabelGeometry]
    ) -> Bool {
        for labelFrame in geometry.frames.all {
            guard safeBounds.contains(labelFrame) else { return false }
            if exclusions.contains(where: { intersects(labelFrame, $0.rect) }) {
                return false
            }
            if playerFrames.contains(where: { bodyID, bodyFrame in
                bodyID != playerID && intersects(labelFrame, bodyFrame)
            }) {
                return false
            }
            if placed.values.contains(where: { other in
                other.frames.all.contains(where: { intersects(labelFrame, $0) })
            }) {
                return false
            }
        }
        for (otherID, other) in placed where otherID != playerID {
            if let otherConnector = other.connector,
               geometry.frames.all.contains(where: { connectorIntersects(otherConnector, $0) }) {
                return false
            }
        }
        guard let connector = geometry.connector else { return true }

        if exclusions.contains(where: { connectorIntersects(connector, $0.rect) }) {
            return false
        }
        if playerFrames.contains(where: { bodyID, bodyFrame in
            bodyID != playerID && connectorIntersects(connector, bodyFrame)
        }) {
            return false
        }
        for (otherID, other) in placed where otherID != playerID {
            if other.frames.all.contains(where: { connectorIntersects(connector, $0) }) {
                return false
            }
            if let otherConnector = other.connector,
               connectorsIntersect(connector, otherConnector) {
                return false
            }
        }
        return true
    }

    private static func audit(
        players: [CourtPlayerPresentation],
        geometries: [String: CourtLabelGeometry],
        playerFrames: [String: CGRect],
        safeBounds: CGRect,
        exclusions: [ResolvedExclusionZone]
    ) -> [CourtLabelLayoutIssue] {
        var issues = Set<CourtLabelLayoutIssue>()
        for player in players {
            guard let geometry = geometries[player.id] else {
                issues.insert(.noLegalPlacement(player.id))
                continue
            }
            for labelFrame in geometry.frames.all {
                if !safeBounds.contains(labelFrame) {
                    issues.insert(.labelOutsideSafeArea(player.id))
                }
                for exclusion in exclusions where intersects(labelFrame, exclusion.rect) {
                    issues.insert(.labelOverlapsExclusion(player.id, exclusion.id))
                }
                for (bodyID, bodyFrame) in playerFrames where bodyID != player.id && intersects(labelFrame, bodyFrame) {
                    issues.insert(.labelOverlapsPlayer(player.id, bodyID))
                }
            }

            if let connector = geometry.connector {
                for exclusion in exclusions where connectorIntersects(connector, exclusion.rect) {
                    issues.insert(.connectorOverlapsExclusion(player.id, exclusion.id))
                }
                for (bodyID, bodyFrame) in playerFrames where bodyID != player.id && connectorIntersects(connector, bodyFrame) {
                    issues.insert(.connectorOverlapsPlayer(player.id, bodyID))
                }
            }
        }

        for firstIndex in players.indices {
            let first = players[firstIndex]
            guard let firstGeometry = geometries[first.id] else { continue }
            for secondIndex in players.indices where secondIndex > firstIndex {
                let second = players[secondIndex]
                guard let secondGeometry = geometries[second.id] else { continue }
                if firstGeometry.frames.all.contains(where: { firstFrame in
                    secondGeometry.frames.all.contains(where: { intersects(firstFrame, $0) })
                }) {
                    issues.insert(.labelsOverlap(first.id, second.id))
                }
                if let firstConnector = firstGeometry.connector,
                   secondGeometry.frames.all.contains(where: { connectorIntersects(firstConnector, $0) }) {
                    issues.insert(.connectorOverlapsLabel(first.id, second.id))
                }
                if let secondConnector = secondGeometry.connector,
                   firstGeometry.frames.all.contains(where: { connectorIntersects(secondConnector, $0) }) {
                    issues.insert(.connectorOverlapsLabel(second.id, first.id))
                }
                if let firstConnector = firstGeometry.connector,
                   let secondConnector = secondGeometry.connector,
                   connectorsIntersect(firstConnector, secondConnector) {
                    issues.insert(.connectorsOverlap(first.id, second.id))
                }
            }
        }
        return Array(issues)
    }

    private static func duplicatePlayerIDs(
        in players: [CourtPlayerPresentation]
    ) -> [String] {
        var seen = Set<String>()
        return players.compactMap { player in
            seen.insert(player.id).inserted ? nil : player.id
        }
    }

    private static func labelOrder(
        _ lhs: CourtPlayerPresentation,
        _ rhs: CourtPlayerPresentation
    ) -> Bool {
        let lhsPriority = labelPriority(for: lhs)
        let rhsPriority = labelPriority(for: rhs)
        if lhsPriority != rhsPriority {
            return lhsPriority < rhsPriority
        }
        if lhs.position.y != rhs.position.y {
            return lhs.position.y > rhs.position.y
        }
        if lhs.position.x != rhs.position.x {
            return lhs.position.x < rhs.position.x
        }
        return lhs.id < rhs.id
    }

    private static func labelPriority(for player: CourtPlayerPresentation) -> Int {
        if player.isKanny { return 0 }
        if player.isBallHandler { return 1 }
        if player.team == .defense { return 2 }
        return 3
    }

    private static func candidatePlacements(
        for player: CourtPlayerPresentation
    ) -> [CourtPlayerLabelPlacement] {
        let isHighCourt = player.position.y > 0.54
        let isLeftSide = player.position.x < 0.5

        let nearby: [CourtPlayerLabelPlacement]
        if player.isKanny {
            nearby = isHighCourt
                ? [.below, .lowerRight, .lowerLeft, .right, .left, .upperRight, .upperLeft, .above]
                : [.below, .right, .left, .above, .lowerRight, .lowerLeft, .upperRight, .upperLeft]
        } else if player.isBallHandler {
            nearby = [.below, .right, .left, .above, .lowerRight, .lowerLeft, .upperRight, .upperLeft]
        } else if player.team == .defense {
            if isHighCourt {
                nearby = isLeftSide
                    ? [.left, .lowerLeft, .below, .right, .upperLeft, .upperRight, .above, .lowerRight]
                    : [.right, .lowerRight, .below, .left, .upperRight, .upperLeft, .above, .lowerLeft]
            } else {
                nearby = isLeftSide
                ? [.above, .left, .upperLeft, .below, .right, .lowerLeft, .upperRight, .lowerRight]
                : [.above, .right, .upperRight, .below, .left, .lowerRight, .upperLeft, .lowerLeft]
            }
        } else if isHighCourt {
            nearby = isLeftSide
                ? [.lowerLeft, .below, .left, .lowerRight, .right, .upperLeft, .upperRight, .above]
                : [.lowerRight, .below, .right, .lowerLeft, .left, .upperRight, .upperLeft, .above]
        } else {
            nearby = [.below, .upperLeft, .upperRight, .above, .left, .right, .lowerLeft, .lowerRight]
        }

        let cornerEscape: [CourtPlayerLabelPlacement]
        if player.isKanny && player.position.y <= 0.22 {
            cornerEscape = isLeftSide
                ? [.farHighAbove, .farWideRight]
                : [.farHighAbove, .farWideLeft]
        } else {
            cornerEscape = []
        }

        return nearby + cornerEscape + detachedCandidates(isHighCourt: isHighCourt, isLeftSide: isLeftSide)
    }

    private static func detachedCandidates(
        isHighCourt: Bool,
        isLeftSide: Bool
    ) -> [CourtPlayerLabelPlacement] {
        let towardInterior: [CourtPlayerLabelPlacement] = isLeftSide
            ? [.farRight, .farUpperRight, .farLowerRight, .farLeft, .farUpperLeft, .farLowerLeft]
            : [.farLeft, .farUpperLeft, .farLowerLeft, .farRight, .farUpperRight, .farLowerRight]
        let vertical: [CourtPlayerLabelPlacement] = isHighCourt
            ? [.farBelow, .farAbove]
            : [.farAbove, .farBelow]
        return vertical + towardInterior
    }

    private static func intersects(_ lhs: CGRect, _ rhs: CGRect) -> Bool {
        lhs.insetBy(dx: -collisionClearance, dy: -collisionClearance)
            .intersects(rhs.insetBy(dx: -collisionClearance, dy: -collisionClearance))
    }

    private static func connectorIntersects(
        _ connector: CourtLabelConnectorGeometry,
        _ rect: CGRect
    ) -> Bool {
        segment(
            from: connector.start,
            to: connector.end,
            intersects: rect.insetBy(dx: -collisionClearance, dy: -collisionClearance)
        )
    }

    private static func connectorsIntersect(
        _ lhs: CourtLabelConnectorGeometry,
        _ rhs: CourtLabelConnectorGeometry
    ) -> Bool {
        segmentsIntersect(
            lhs.start,
            lhs.end,
            rhs.start,
            rhs.end
        )
    }

    private static func segment(
        from start: CGPoint,
        to end: CGPoint,
        intersects rect: CGRect
    ) -> Bool {
        let delta = CGPoint(x: end.x - start.x, y: end.y - start.y)
        var lowerBound: CGFloat = 0
        var upperBound: CGFloat = 1

        func clip(_ direction: CGFloat, _ distance: CGFloat) -> Bool {
            if abs(direction) < .ulpOfOne {
                return distance >= 0
            }
            let boundary = distance / direction
            if direction < 0 {
                lowerBound = max(lowerBound, boundary)
            } else {
                upperBound = min(upperBound, boundary)
            }
            return lowerBound <= upperBound
        }

        return clip(-delta.x, start.x - rect.minX)
            && clip(delta.x, rect.maxX - start.x)
            && clip(-delta.y, start.y - rect.minY)
            && clip(delta.y, rect.maxY - start.y)
    }

    private static func segmentsIntersect(
        _ firstStart: CGPoint,
        _ firstEnd: CGPoint,
        _ secondStart: CGPoint,
        _ secondEnd: CGPoint
    ) -> Bool {
        let firstBounds = CGRect(
            x: min(firstStart.x, firstEnd.x),
            y: min(firstStart.y, firstEnd.y),
            width: abs(firstEnd.x - firstStart.x),
            height: abs(firstEnd.y - firstStart.y)
        ).insetBy(dx: -collisionClearance, dy: -collisionClearance)
        let secondBounds = CGRect(
            x: min(secondStart.x, secondEnd.x),
            y: min(secondStart.y, secondEnd.y),
            width: abs(secondEnd.x - secondStart.x),
            height: abs(secondEnd.y - secondStart.y)
        ).insetBy(dx: -collisionClearance, dy: -collisionClearance)
        guard firstBounds.intersects(secondBounds) else { return false }

        func cross(_ origin: CGPoint, _ first: CGPoint, _ second: CGPoint) -> CGFloat {
            (first.x - origin.x) * (second.y - origin.y)
                - (first.y - origin.y) * (second.x - origin.x)
        }

        let firstSecondStart = cross(firstStart, firstEnd, secondStart)
        let firstSecondEnd = cross(firstStart, firstEnd, secondEnd)
        let secondFirstStart = cross(secondStart, secondEnd, firstStart)
        let secondFirstEnd = cross(secondStart, secondEnd, firstEnd)
        return firstSecondStart * firstSecondEnd <= 0
            && secondFirstStart * secondFirstEnd <= 0
    }
}

private struct ResolvedExclusionZone {
    let id: String
    let rect: CGRect
}
