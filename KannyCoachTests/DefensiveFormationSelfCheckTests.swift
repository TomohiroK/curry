import Foundation
import XCTest
@testable import KannyCoach

final class DefensiveFormationSelfCheckTests: XCTestCase {
    func testEveryCoreDiagramPassesTheSharedCourtLayoutAudit() throws {
        let content = try loadCoreContent()
        let validator = DefensiveCourtLayoutValidator()

        for formation in content.formations {
            XCTAssertTrue(
                validator.formationIssues(for: formation).isEmpty,
                "\(formation.id.rawValue) has an invalid offensive court plan."
            )
        }

        for pattern in content.defensivePatterns {
            XCTAssertTrue(
                validator.definitionIssues(for: pattern).isEmpty,
                "\(pattern.id.rawValue) has an invalid diagram definition."
            )

            XCTAssertEqual(
                Set(pattern.courtDiagrams.map(\.formationID)),
                pattern.compatibleFormationIDs,
                "\(pattern.id.rawValue) must author exactly one diagram for every compatible formation."
            )

            for formation in content.formations where pattern.isCompatible(with: formation.id) {
                XCTAssertTrue(
                    validator.validationIssues(for: pattern, in: formation).isEmpty,
                    "\(pattern.id.rawValue) does not form a valid diagram for \(formation.id.rawValue)."
                )
            }
        }
    }

    func testEveryDiagramHasAnExplicitRoleForEveryDefender() throws {
        let content = try loadCoreContent()

        for pattern in content.defensivePatterns {
            let assignmentIDs = Set(pattern.assignments.map(\.id))
            XCTAssertEqual(pattern.assignments.count, 5, "\(pattern.id.rawValue) must have five defenders.")

            for diagram in pattern.courtDiagrams {
                XCTAssertEqual(diagram.placements.count, 5, "\(pattern.id.rawValue) needs five placements.")
                XCTAssertEqual(
                    Set(diagram.placements.map(\.assignmentID)),
                    assignmentIDs,
                    "\(pattern.id.rawValue).\(diagram.formationID.rawValue) must place every defender exactly once."
                )
                XCTAssertTrue(
                    diagram.placements.allSatisfy { CourtLayout.isPlayableFloor($0.position) },
                    "\(pattern.id.rawValue).\(diagram.formationID.rawValue) places a defender outside the playable floor."
                )
            }
        }
    }

    func testEveryNamedTacticalSpotFitsTheCalibratedCourtFloorPolygon() {
        for spot in TacticalSpot.allCases {
            XCTAssertTrue(
                CourtLayout.isPlayableFloor(CourtLayout.point(for: spot)),
                "\(spot.rawValue) is outside the calibrated player-footprint floor."
            )
        }
    }

    func testValidatorRejectsDefenderOutsideCourtFloor() throws {
        let issues = try issuesForWideFlatDiagram { diagram in
            replacing(placementID: "flat_kanny", in: diagram) { placement in
                replacing(placement, position: CourtPlanPoint(x: 0.98, y: 0.30))
            }
        }

        XCTAssertTrue(issues.contains(.unplayableDefenderPosition("wide_pin_down", "flat_kanny")))
    }

    func testValidatorRejectsDefenderInBasketAndBackboardExclusionZone() throws {
        XCTAssertFalse(CourtLayout.isPlayableFloor(CourtLayout.basketTarget))

        let issues = try issuesForWideFlatDiagram { diagram in
            replacing(placementID: "flat_kanny", in: diagram) { placement in
                replacing(placement, position: CourtLayout.basketTarget)
            }
        }

        XCTAssertTrue(issues.contains(.unplayableDefenderPosition("wide_pin_down", "flat_kanny")))
    }

    func testValidatorRejectsOverlappingDefenders() throws {
        let issues = try issuesForWideFlatDiagram { diagram in
            let kannyPosition = placement(id: "flat_kanny", in: diagram).position
            return replacing(placementID: "flat_ball", in: diagram) { placement in
                replacing(placement, position: kannyPosition)
            }
        }

        XCTAssertTrue(issues.contains(.overlappingDefenders("wide_pin_down", "flat_kanny", "flat_ball")))
    }

    func testValidatorRejectsDefenderOverlappingAnOffensivePlayer() throws {
        let issues = try issuesForWideFlatDiagram { diagram in
            replacing(placementID: "flat_ball", in: diagram) { placement in
                replacing(placement, position: CourtLayout.point(for: .top))
            }
        }

        XCTAssertTrue(issues.contains(.defenderOverlapsOffense(
            "wide_pin_down",
            "flat_ball",
            .primaryBallHandler
        )))
    }

    func testValidatorRejectsUndeclaredUnmarkedOffenseRole() throws {
        let issues = try issuesForWideFlatDiagram { diagram in
            replacing(placementID: "flat_wing", in: diagram) { placement in
                replacing(placement, targetRole: .kanny)
            }
        }

        XCTAssertTrue(issues.contains(.unmarkedOffenseRole("wide_pin_down", .wing)))
    }

    func testValidatorRejectsDuplicatePrimaryCoverage() throws {
        let issues = try issuesForWideFlatDiagram { diagram in
            replacing(placementID: "flat_wing", in: diagram) { placement in
                replacing(placement, targetRole: .kanny, isPrimaryCoverage: true)
            }
        }

        XCTAssertTrue(issues.contains(.duplicatePrimaryCoverage("wide_pin_down", .kanny)))
    }

    func testValidatorRejectsMissingPrimaryCoverage() throws {
        let issues = try issuesForWideFlatDiagram { diagram in
            replacing(placementID: "flat_kanny", in: diagram) { placement in
                replacing(placement, isPrimaryCoverage: false)
            }
        }

        XCTAssertTrue(issues.contains(.missingPrimaryCoverage("wide_pin_down", .kanny)))
    }

    func testValidatorRejectsRimProtectionAwayFromTheRim() throws {
        let issues = try issuesForWideFlatDiagram { diagram in
            replacing(placementID: "flat_helper", in: diagram) { placement in
                replacing(placement, coverageKind: .rimProtection)
            }
        }

        XCTAssertTrue(issues.contains(.rimProtectionOutsidePaint("wide_pin_down", "flat_helper")))
    }

    func testValidatorRejectsAnOffensiveRoleAssignedToADefender() throws {
        let content = try loadCoreContent()
        let pattern = try XCTUnwrap(content.defensivePattern(withID: "flat"))
        let invalidAssignment = try XCTUnwrap(pattern.assignments.first)
        let invalidPattern = DefensivePatternDefinition(
            id: pattern.id,
            displayNameJP: pattern.displayNameJP,
            displayNameEN: pattern.displayNameEN,
            family: pattern.family,
            compatibleFormationIDs: pattern.compatibleFormationIDs,
            assignments: [
                DefenderAssignment(
                    id: invalidAssignment.id,
                    defenderRole: .kanny,
                    responsibilityTags: invalidAssignment.responsibilityTags
                )
            ] + Array(pattern.assignments.dropFirst()),
            courtDiagrams: pattern.courtDiagrams,
            protectedTags: pattern.protectedTags,
            concededTags: pattern.concededTags,
            predictionResponseRules: pattern.predictionResponseRules,
            glossaryEntryID: pattern.glossaryEntryID,
            basePatternID: pattern.basePatternID,
            meaningfulDifference: pattern.meaningfulDifference,
            iconAssetID: pattern.iconAssetID
        )

        let issues = DefensiveCourtLayoutValidator().definitionIssues(for: invalidPattern)

        XCTAssertTrue(issues.contains(.invalidDefenderRole(invalidAssignment.id, .kanny)))
    }

    func testValidatorRejectsDuplicateOffensePlayerIDsBeforeRendering() throws {
        let content = try loadCoreContent()
        let formation = try XCTUnwrap(content.formation(withID: "wide_pin_down"))
        let duplicateID = try XCTUnwrap(formation.players.first?.id)
        let duplicateFormation = FormationDefinition(
            id: formation.id,
            displayNameJP: formation.displayNameJP,
            displayNameEN: formation.displayNameEN,
            players: formation.players.enumerated().map { index, player in
                index == 1
                    ? FormationPlayer(id: duplicateID, role: player.role, spot: player.spot, facing: player.facing)
                    : player
            }
        )

        let issues = DefensiveCourtLayoutValidator().formationIssues(for: duplicateFormation)

        XCTAssertTrue(issues.contains(.duplicateOffensePlayerID(duplicateID)))
    }

    func testValidatorRejectsOffenseAndDefenseRenderedIDCollision() throws {
        let content = try loadCoreContent()
        let formation = try XCTUnwrap(content.formation(withID: "wide_pin_down"))
        let pattern = try XCTUnwrap(content.defensivePattern(withID: "flat"))
        let collisionID = "flat_kanny"
        let invalidFormation = FormationDefinition(
            id: formation.id,
            displayNameJP: formation.displayNameJP,
            displayNameEN: formation.displayNameEN,
            players: formation.players.map { player in
                player.role == .kanny
                    ? FormationPlayer(id: collisionID, role: player.role, spot: player.spot, facing: player.facing)
                    : player
            }
        )

        let issues = DefensiveCourtLayoutValidator().validationIssues(for: pattern, in: invalidFormation)

        XCTAssertTrue(issues.contains(.duplicateRenderedPlayerID(formation.id, collisionID)))
        XCTAssertNil(CourtPresentationBuilder.players(
            formation: invalidFormation,
            pattern: pattern,
            ballHandlerRole: .primaryBallHandler
        ))
    }

    func testBuilderRejectsDuplicateAssignmentsWithoutTrapping() throws {
        let content = try loadCoreContent()
        let formation = try XCTUnwrap(content.formation(withID: "wide_pin_down"))
        let pattern = try XCTUnwrap(content.defensivePattern(withID: "flat"))
        let diagram = try XCTUnwrap(pattern.courtDiagram(for: formation.id))
        let duplicate = try XCTUnwrap(pattern.assignments.first)
        let assignments = [duplicate, duplicate] + Array(pattern.assignments.dropFirst(2))

        XCTAssertNil(CourtPresentationBuilder.players(
            formation: formation,
            diagram: diagram,
            assignments: assignments,
            ballHandlerRole: .primaryBallHandler
        ))
    }

    func testEmptyCourtStateCannotInventAPlayerPlacement() {
        XCTAssertTrue(CourtSceneState.empty.players.isEmpty)
    }

    func testNearCourtPlayersRenderInFrontOfFarCourtPlayers() {
        let near = NormalizedCourtPoint(x: 0.50, y: 0.20)
        let far = NormalizedCourtPoint(x: 0.50, y: 0.70)

        XCTAssertGreaterThan(CourtLayout.depth(for: near), CourtLayout.depth(for: far))
        XCTAssertGreaterThan(CourtLayout.playerScale(for: near), CourtLayout.playerScale(for: far))
    }

    func testDefenderFacingIsDerivedFromItsDiagramPositionAndTarget() {
        XCTAssertEqual(
            CourtLayout.facing(
                from: CourtPlanPoint(x: 0.82, y: 0.15),
                toward: CourtPlanPoint(x: 0.87, y: 0.12)
            ),
            .right
        )
        XCTAssertEqual(
            CourtLayout.facing(
                from: CourtPlanPoint(x: 0.45, y: 0.63),
                toward: CourtPlanPoint(x: 0.50, y: 0.63)
            ),
            .right
        )
    }

    private func issuesForWideFlatDiagram(
        _ mutate: (DefensiveCourtDiagram) -> DefensiveCourtDiagram
    ) throws -> [DefensiveCourtLayoutIssue] {
        let content = try loadCoreContent()
        guard let pattern = content.defensivePattern(withID: "flat"),
              let formation = content.formation(withID: "wide_pin_down"),
              let diagram = pattern.courtDiagram(for: formation.id) else {
            throw XCTSkip("The flat wide-pin-down court diagram is unavailable.")
        }

        return DefensiveCourtLayoutValidator().validationIssues(
            for: replacing(pattern, diagram: mutate(diagram)),
            in: formation
        )
    }

    private func replacing(
        _ pattern: DefensivePatternDefinition,
        diagram replacement: DefensiveCourtDiagram
    ) -> DefensivePatternDefinition {
        DefensivePatternDefinition(
            id: pattern.id,
            displayNameJP: pattern.displayNameJP,
            displayNameEN: pattern.displayNameEN,
            family: pattern.family,
            compatibleFormationIDs: pattern.compatibleFormationIDs,
            assignments: pattern.assignments,
            courtDiagrams: pattern.courtDiagrams.map {
                $0.formationID == replacement.formationID ? replacement : $0
            },
            protectedTags: pattern.protectedTags,
            concededTags: pattern.concededTags,
            predictionResponseRules: pattern.predictionResponseRules,
            glossaryEntryID: pattern.glossaryEntryID,
            basePatternID: pattern.basePatternID,
            meaningfulDifference: pattern.meaningfulDifference,
            iconAssetID: pattern.iconAssetID
        )
    }

    private func replacing(
        placementID: String,
        in diagram: DefensiveCourtDiagram,
        transform: (DefensiveCourtDiagramPlacement) -> DefensiveCourtDiagramPlacement
    ) -> DefensiveCourtDiagram {
        DefensiveCourtDiagram(
            formationID: diagram.formationID,
            placements: diagram.placements.map {
                $0.assignmentID == placementID ? transform($0) : $0
            },
            concededRoles: diagram.concededRoles
        )
    }

    private func replacing(
        _ placement: DefensiveCourtDiagramPlacement,
        targetRole: PlayerRole? = nil,
        coverageKind: DefensiveCoverageKind? = nil,
        isPrimaryCoverage: Bool? = nil,
        position: CourtPlanPoint? = nil
    ) -> DefensiveCourtDiagramPlacement {
        DefensiveCourtDiagramPlacement(
            assignmentID: placement.assignmentID,
            targetRole: targetRole ?? placement.targetRole,
            coverageKind: coverageKind ?? placement.coverageKind,
            isPrimaryCoverage: isPrimaryCoverage ?? placement.isPrimaryCoverage,
            position: position ?? placement.position
        )
    }

    private func placement(id: String, in diagram: DefensiveCourtDiagram) -> DefensiveCourtDiagramPlacement {
        guard let placement = diagram.placements.first(where: { $0.assignmentID == id }) else {
            fatalError("Missing expected test placement: \(id)")
        }
        return placement
    }

    private func loadCoreContent() throws -> ScenarioContent {
        try ContentLoader().load(from: coreContentURL())
    }

    private func coreContentURL() throws -> URL {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let repositoryURL = testFileURL.deletingLastPathComponent().deletingLastPathComponent()
        let url = repositoryURL
            .appendingPathComponent("KannyCoach")
            .appendingPathComponent("Content")
            .appendingPathComponent("Core")
            .appendingPathComponent("core_scenario.json")
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw XCTSkip("The source content file is unavailable at \(url.path).")
        }
        return url
    }
}
