import Foundation

/// Builds the exact player presentations used by SpriteKit from one canonical
/// formation and one canonical defense diagram. Tests use the same builder so
/// a new diagram cannot pass data validation while drifting in the renderer.
enum CourtPresentationBuilder {
    private static let expectedPlayerCount = 5

    static func players(
        formation: FormationDefinition,
        pattern: DefensivePatternDefinition,
        ballHandlerRole: PlayerRole
    ) -> [CourtPlayerPresentation]? {
        let matchingDiagrams = pattern.courtDiagrams.filter { $0.formationID == formation.id }
        let validator = DefensiveCourtLayoutValidator()
        guard matchingDiagrams.count == 1,
              let diagram = matchingDiagrams.first,
              validator.formationIssues(for: formation).isEmpty,
              validator.definitionIssues(for: pattern).isEmpty,
              validator.validationIssues(for: pattern, in: formation).isEmpty else {
            return nil
        }
        return players(
            formation: formation,
            diagram: diagram,
            assignments: pattern.assignments,
            ballHandlerRole: ballHandlerRole
        )
    }

    static func players(
        formation: FormationDefinition,
        diagram: DefensiveCourtDiagram,
        assignments: [DefenderAssignment],
        ballHandlerRole: PlayerRole
    ) -> [CourtPlayerPresentation]? {
        guard diagram.formationID == formation.id,
              formation.players.count == expectedPlayerCount,
              assignments.count == expectedPlayerCount,
              diagram.placements.count == expectedPlayerCount,
              formation.players.contains(where: { $0.role == ballHandlerRole }),
              Set(formation.players.map(\.id)).count == formation.players.count,
              Set(formation.players.map(\.role)).count == formation.players.count,
              Set(assignments.map(\.id)).count == assignments.count,
              Set(diagram.placements.map(\.assignmentID)).count == diagram.placements.count,
              diagram.placements.allSatisfy({ CourtLayout.isPlayableFloor($0.position) }) else {
            return nil
        }

        let offense = formation.players.map { player in
            CourtPlayerPresentation(
                id: player.id,
                displayName: shortName(for: player.role),
                roleLabel: offensiveRoleLabel(for: player.role),
                position: CourtLayout.displayPoint(for: player.spot),
                team: .offense,
                facing: facing(for: player.facing),
                isKanny: player.role == .kanny,
                isBallHandler: player.role == ballHandlerRole
            )
        }
        var assignmentsByID = [String: DefenderAssignment]()
        for assignment in assignments {
            guard assignmentsByID[assignment.id] == nil else { return nil }
            assignmentsByID[assignment.id] = assignment
        }
        var offenseByRole = [PlayerRole: FormationPlayer]()
        for player in formation.players {
            guard offenseByRole[player.role] == nil else { return nil }
            offenseByRole[player.role] = player
        }
        let defense = diagram.placements.enumerated().compactMap { index, placement -> CourtPlayerPresentation? in
            guard let assignment = assignmentsByID[placement.assignmentID],
                  let target = offenseByRole[placement.targetRole] else {
                return nil
            }
            return CourtPlayerPresentation(
                id: assignment.id,
                displayName: "D\(index + 1)",
                roleLabel: defensiveRoleLabel(for: placement),
                position: CourtLayout.displayPoint(from: placement.position),
                team: .defense,
                facing: CourtLayout.facing(
                    from: placement.position,
                    toward: CourtLayout.point(for: target.spot)
                )
            )
        }

        guard offense.count == formation.players.count,
              defense.count == diagram.placements.count,
              Set(defense.map(\.id)).count == defense.count,
              Set(offense.map(\.id)).isDisjoint(with: Set(defense.map(\.id))) else {
            return nil
        }
        return offense + defense
    }

    static func shortName(for role: PlayerRole) -> String {
        switch role {
        case .kanny: "KANNY"
        case .primaryBallHandler: "P1"
        case .wing: "P2"
        case .screener: "P3"
        case .big: "P4"
        case .pointOfAttackDefender, .helperDefender, .rimProtector: "D"
        }
    }

    static func offensiveRoleLabel(for role: PlayerRole) -> String {
        switch role {
        case .kanny: L10n.string("role.kanny", fallback: "シューター")
        case .primaryBallHandler: L10n.string("role.ballHandler", fallback: "ボール")
        case .wing: L10n.string("role.wing", fallback: "ウイング")
        case .screener: L10n.string("role.screener", fallback: "スクリーン")
        case .big: L10n.string("role.big", fallback: "ビッグ")
        case .pointOfAttackDefender: L10n.string("role.pointDefense", fallback: "オンボール")
        case .helperDefender: L10n.string("role.helper", fallback: "ヘルプ")
        case .rimProtector: L10n.string("role.rimProtector", fallback: "リム")
        }
    }

    static func defensiveRoleLabel(for placement: DefensiveCourtDiagramPlacement) -> String {
        switch placement.coverageKind {
        case .doubleTeam:
            return "ダブル"
        case .help:
            return "ローマンヘルプ"
        case .rimProtection:
            return "リムプロテクト"
        case .man:
            break
        }

        switch placement.targetRole {
        case .kanny:
            return "カニー担当"
        case .primaryBallHandler:
            return "ボールマン担当"
        case .screener:
            return "スクリーン担当"
        case .wing:
            return "ウイング担当"
        case .big:
            return "ビッグ担当"
        case .pointOfAttackDefender, .helperDefender, .rimProtector:
            return "守備"
        }
    }

    private static func facing(for direction: FacingDirection) -> CourtFacingDirection {
        switch direction {
        case .left: .left
        case .right: .right
        case .towardBasket: .up
        case .awayFromBasket: .down
        }
    }
}
