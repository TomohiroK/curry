import Foundation

/// Machine-readable failures for the canonical top-down defense diagram.
/// These are intentionally independent from SpriteKit so bad content fails at
/// load time instead of becoming a visual defect on a device.
enum DefensiveCourtLayoutIssue: Equatable, Sendable {
    case invalidOffensePlayerCount(Int)
    case duplicateOffensePlayerID(String)
    case duplicateOffenseRole(PlayerRole)
    case missingOffenseRole(PlayerRole)
    case invalidOffenseRole(PlayerRole)
    case unplayableOffensePosition(PlayerRole)
    case overlappingOffense(PlayerRole, PlayerRole)
    case invalidDefenderCount(Int)
    case duplicateAssignmentID(String)
    case duplicateRenderedPlayerID(FormationID, String)
    case invalidDefenderRole(String, PlayerRole)
    case duplicateDiagram(FormationID)
    case diagramForUnsupportedFormation(FormationID)
    case missingDiagram(FormationID)
    case invalidPlacementCount(FormationID, Int)
    case duplicatePlacementAssignment(FormationID, String)
    case missingPlacementAssignment(FormationID, String)
    case unknownPlacementAssignment(FormationID, String)
    case unknownTargetRole(FormationID, PlayerRole)
    case invalidConcededRole(FormationID, PlayerRole)
    case unplayableDefenderPosition(FormationID, String)
    case overlappingDefenders(FormationID, String, String)
    case defenderOverlapsOffense(FormationID, String, PlayerRole)
    case targetTooFar(FormationID, String, PlayerRole)
    case targetTooClose(FormationID, String, PlayerRole)
    case rimProtectionOutsidePaint(FormationID, String)
    case doubleTeamCannotBePrimary(FormationID, String)
    case missingPrimaryCoverage(FormationID, PlayerRole)
    case duplicatePrimaryCoverage(FormationID, PlayerRole)
    case unmarkedOffenseRole(FormationID, PlayerRole)
    case concededRoleIsCovered(FormationID, PlayerRole)
}

/// Validates authored defense diagrams against the same court geometry used by
/// the renderer. The diagram, not tag-based rendering heuristics, is the
/// authority for coordinates, defensive targets, and depth order.
struct DefensiveCourtLayoutValidator: Sendable {
    private static let requiredPlayerCount = 5
    private static let requiredOffenseRoles: Set<PlayerRole> = [
        .kanny,
        .primaryBallHandler,
        .wing,
        .screener,
        .big
    ]
    private static let supportedDefenderRoles: Set<PlayerRole> = [
        .pointOfAttackDefender,
        .helperDefender,
        .rimProtector
    ]

    func formationIssues(for formation: FormationDefinition) -> [DefensiveCourtLayoutIssue] {
        var issues: [DefensiveCourtLayoutIssue] = []
        guard formation.players.count == Self.requiredPlayerCount else {
            return [.invalidOffensePlayerCount(formation.players.count)]
        }

        var playerIDs = Set<String>()
        var roles = Set<PlayerRole>()
        for player in formation.players {
            if !playerIDs.insert(player.id).inserted {
                issues.append(.duplicateOffensePlayerID(player.id))
            }
            if !roles.insert(player.role).inserted {
                issues.append(.duplicateOffenseRole(player.role))
            }
            if !Self.requiredOffenseRoles.contains(player.role) {
                issues.append(.invalidOffenseRole(player.role))
            }
            if !CourtLayout.isPlayableFloor(CourtLayout.point(for: player.spot)) {
                issues.append(.unplayableOffensePosition(player.role))
            }
        }
        for role in Self.requiredOffenseRoles where !roles.contains(role) {
            issues.append(.missingOffenseRole(role))
        }
        for firstIndex in formation.players.indices {
            let first = formation.players[firstIndex]
            let firstPosition = CourtLayout.point(for: first.spot)
            for secondIndex in formation.players.indices where secondIndex > firstIndex {
                let second = formation.players[secondIndex]
                if firstPosition.distance(to: CourtLayout.point(for: second.spot)) < CourtLayout.minimumPlayerSeparation {
                    issues.append(.overlappingOffense(first.role, second.role))
                }
            }
        }
        return issues
    }

    func definitionIssues(for pattern: DefensivePatternDefinition) -> [DefensiveCourtLayoutIssue] {
        var issues: [DefensiveCourtLayoutIssue] = []
        if pattern.assignments.count != Self.requiredPlayerCount {
            issues.append(.invalidDefenderCount(pattern.assignments.count))
        }

        var assignmentIDs = Set<String>()
        for assignment in pattern.assignments {
            if !assignmentIDs.insert(assignment.id).inserted {
                issues.append(.duplicateAssignmentID(assignment.id))
            }
            if !Self.supportedDefenderRoles.contains(assignment.defenderRole) {
                issues.append(.invalidDefenderRole(assignment.id, assignment.defenderRole))
            }
        }

        var diagramIDs = Set<FormationID>()
        for diagram in pattern.courtDiagrams {
            if !diagramIDs.insert(diagram.formationID).inserted {
                issues.append(.duplicateDiagram(diagram.formationID))
            }
            if !pattern.isCompatible(with: diagram.formationID) {
                issues.append(.diagramForUnsupportedFormation(diagram.formationID))
            }
        }
        for formationID in pattern.compatibleFormationIDs where !diagramIDs.contains(formationID) {
            issues.append(.missingDiagram(formationID))
        }
        return issues
    }

    func validationIssues(
        for pattern: DefensivePatternDefinition,
        in formation: FormationDefinition
    ) -> [DefensiveCourtLayoutIssue] {
        let matchingDiagrams = pattern.courtDiagrams.filter { $0.formationID == formation.id }
        guard matchingDiagrams.count == 1, let diagram = matchingDiagrams.first else {
            return [.missingDiagram(formation.id)]
        }

        var issues: [DefensiveCourtLayoutIssue] = []
        if diagram.placements.count != Self.requiredPlayerCount {
            issues.append(.invalidPlacementCount(formation.id, diagram.placements.count))
        }

        let assignmentIDs = Set(pattern.assignments.map(\.id))
        let offensePlayerIDs = Set(formation.players.map(\.id))
        for identifier in assignmentIDs.intersection(offensePlayerIDs).sorted() {
            issues.append(.duplicateRenderedPlayerID(formation.id, identifier))
        }
        var placementIDs = Set<String>()
        for placement in diagram.placements {
            if !placementIDs.insert(placement.assignmentID).inserted {
                issues.append(.duplicatePlacementAssignment(formation.id, placement.assignmentID))
            }
            if !assignmentIDs.contains(placement.assignmentID) {
                issues.append(.unknownPlacementAssignment(formation.id, placement.assignmentID))
            }
            if !CourtLayout.isPlayableFloor(placement.position) {
                issues.append(.unplayableDefenderPosition(formation.id, placement.assignmentID))
            }
            if placement.coverageKind == .rimProtection,
               !CourtLayout.isRimProtectionPosition(placement.position) {
                issues.append(.rimProtectionOutsidePaint(formation.id, placement.assignmentID))
            }
            if placement.coverageKind == .doubleTeam, placement.isPrimaryCoverage {
                issues.append(.doubleTeamCannotBePrimary(formation.id, placement.assignmentID))
            }
        }
        for assignmentID in assignmentIDs where !placementIDs.contains(assignmentID) {
            issues.append(.missingPlacementAssignment(formation.id, assignmentID))
        }

        var offenseByRole = [PlayerRole: FormationPlayer]()
        for player in formation.players {
            offenseByRole[player.role] = player
        }
        let offenseRoles = Set(offenseByRole.keys)
        for role in diagram.concededRoles where !offenseRoles.contains(role) {
            issues.append(.invalidConcededRole(formation.id, role))
        }

        var placementsByTarget = [PlayerRole: [DefensiveCourtDiagramPlacement]]()
        for placement in diagram.placements {
            guard let target = offenseByRole[placement.targetRole] else {
                issues.append(.unknownTargetRole(formation.id, placement.targetRole))
                continue
            }

            placementsByTarget[placement.targetRole, default: []].append(placement)
            let targetPosition = CourtLayout.point(for: target.spot)
            let distance = placement.position.distance(to: targetPosition)
            if distance < CourtLayout.minimumMatchupSeparation {
                issues.append(.targetTooClose(formation.id, placement.assignmentID, placement.targetRole))
            }
            if distance > CourtLayout.maximumCoverageDistance(for: placement.coverageKind) {
                issues.append(.targetTooFar(formation.id, placement.assignmentID, placement.targetRole))
            }
        }

        for role in offenseRoles {
            let coverage = placementsByTarget[role, default: []]
            if diagram.concededRoles.contains(role) {
                if !coverage.isEmpty {
                    issues.append(.concededRoleIsCovered(formation.id, role))
                }
                continue
            }

            guard !coverage.isEmpty else {
                issues.append(.unmarkedOffenseRole(formation.id, role))
                continue
            }

            let primaryCoverage = coverage.filter(\.isPrimaryCoverage)
            if primaryCoverage.isEmpty {
                issues.append(.missingPrimaryCoverage(formation.id, role))
            } else if primaryCoverage.count > 1 {
                issues.append(.duplicatePrimaryCoverage(formation.id, role))
            }
        }

        appendOverlapIssues(
            placements: diagram.placements,
            formation: formation,
            into: &issues
        )
        return issues
    }

    private func appendOverlapIssues(
        placements: [DefensiveCourtDiagramPlacement],
        formation: FormationDefinition,
        into issues: inout [DefensiveCourtLayoutIssue]
    ) {
        for firstIndex in placements.indices {
            let first = placements[firstIndex]
            for secondIndex in placements.indices where secondIndex > firstIndex {
                let second = placements[secondIndex]
                if first.position.distance(to: second.position) < CourtLayout.minimumPlayerSeparation {
                    issues.append(.overlappingDefenders(formation.id, first.assignmentID, second.assignmentID))
                }
            }
        }

        for placement in placements {
            for player in formation.players {
                let playerPosition = CourtLayout.point(for: player.spot)
                if placement.position.distance(to: playerPosition) < CourtLayout.minimumMatchupSeparation {
                    issues.append(.defenderOverlapsOffense(formation.id, placement.assignmentID, player.role))
                }
            }
        }
    }
}
