import Foundation
import XCTest
@testable import KannyCoach

final class CourtLabelLayoutSelfCheckTests: XCTestCase {
    private static let supportedLandscapeViewports = [
        CGSize(width: 844, height: 390),
        CGSize(width: 932, height: 430),
        CGSize(width: 1_024, height: 768),
        CGSize(width: 1_366, height: 1_024)
    ]

    func testEveryCoreDiagramHasACollisionFreeSituationLabelLayout() throws {
        let content = try loadCoreContent()

        for pattern in content.defensivePatterns {
            for formation in content.formations where pattern.isCompatible(with: formation.id) {
                let players = try XCTUnwrap(
                    CourtPresentationBuilder.players(
                        formation: formation,
                        pattern: pattern,
                        ballHandlerRole: .primaryBallHandler
                    ),
                    "Missing renderer projection for \(pattern.id.rawValue).\(formation.id.rawValue)"
                )

                for viewport in Self.supportedLandscapeViewports {
                    let result = CourtLabelLayoutResolver.resolve(
                        players: players,
                        sceneSize: viewport,
                        exclusionZones: SituationBriefChromeLayout.conservativeLabelExclusionZones(
                            for: viewport,
                            includesHint: false
                        ),
                        labelMode: .identity
                    )

                    XCTAssertTrue(
                        result.isValid,
                        "\(pattern.id.rawValue).\(formation.id.rawValue), \(Int(viewport.width))x\(Int(viewport.height)): \(result.issues)"
                    )
                    XCTAssertEqual(result.geometries.count, players.count)
                    XCTAssertTrue(result.geometries.values.allSatisfy { $0.frames.role == nil })
                }
            }
        }
    }

    func testLabelLayoutIsStableWhenPlayerInputOrderChanges() throws {
        let content = try loadCoreContent()
        let pattern = try XCTUnwrap(content.defensivePattern(withID: "basic_chase"))
        let formation = try XCTUnwrap(content.formation(withID: "wide_pin_down"))
        let players = try XCTUnwrap(
            CourtPresentationBuilder.players(
                formation: formation,
                pattern: pattern,
                ballHandlerRole: .primaryBallHandler
            )
        )
        let viewport = Self.supportedLandscapeViewports[1]
        let zones = SituationBriefChromeLayout.conservativeLabelExclusionZones(
            for: viewport,
            includesHint: false
        )

        let ordered = CourtLabelLayoutResolver.resolve(
            players: players,
            sceneSize: viewport,
            exclusionZones: zones
        )
        let reversed = CourtLabelLayoutResolver.resolve(
            players: Array(players.reversed()),
            sceneSize: viewport,
            exclusionZones: zones
        )

        XCTAssertTrue(ordered.isValid)
        XCTAssertTrue(reversed.isValid)
        XCTAssertEqual(
            Dictionary(uniqueKeysWithValues: ordered.geometries.map { ($0.key, $0.value.placement) }),
            Dictionary(uniqueKeysWithValues: reversed.geometries.map { ($0.key, $0.value.placement) })
        )
    }

    func testLabelLayoutRejectsAViewportWithNoLegalLabelSpace() {
        let viewport = CGSize(width: 844, height: 390)
        let player = CourtPlayerPresentation(
            id: "kanny",
            displayName: "KANNY",
            roleLabel: "シューター",
            position: .init(x: 0.50, y: 0.50),
            team: .offense,
            isKanny: true
        )
        let fullyReserved = CourtLabelExclusionZone(
            id: "blocked",
            rect: .init(x: 0, y: 0, width: 1, height: 1)
        )

        let result = CourtLabelLayoutResolver.resolve(
            players: [player],
            sceneSize: viewport,
            exclusionZones: [fullyReserved]
        )

        XCTAssertFalse(result.isValid)
        XCTAssertTrue(result.issues.contains(.noLegalPlacement("kanny")))
        XCTAssertTrue(result.geometries.isEmpty)
    }

    func testLabelLayoutRejectsDuplicatePlayerIDs() {
        let first = CourtPlayerPresentation(
            id: "duplicate",
            displayName: "P1",
            roleLabel: "ボール",
            position: .init(x: 0.30, y: 0.30),
            team: .offense
        )
        let second = CourtPlayerPresentation(
            id: "duplicate",
            displayName: "D1",
            roleLabel: "ボールマン担当",
            position: .init(x: 0.60, y: 0.30),
            team: .defense
        )

        let result = CourtLabelLayoutResolver.resolve(
            players: [first, second],
            sceneSize: Self.supportedLandscapeViewports[0]
        )

        XCTAssertEqual(result.issues, [.duplicatePlayerID("duplicate")])
        XCTAssertTrue(result.geometries.isEmpty)
    }

    func testDetachedConnectorCannotCrossReservedChrome() throws {
        let viewport = Self.supportedLandscapeViewports[0]
        let player = CourtPlayerPresentation(
            id: "kanny",
            displayName: "KANNY",
            roleLabel: "シューター",
            position: .init(x: 0.50, y: 0.50),
            team: .offense,
            isKanny: true
        )
        let courtPoint = CourtSceneGeometry.point(for: player.position, in: viewport)
        let scale = CourtLayout.playerScale(for: player.position)
        let otherCandidateCenters = CourtPlayerLabelPlacement.allCases
            .filter { $0 != .farAbove }
            .map { placement in
                CourtLabelLayout.plateFrames(
                    for: player,
                    placement: placement,
                    at: courtPoint,
                    scale: scale,
                    labelMode: .identity
                ).name
            }
            .enumerated()
            .map { index, frame in
                exclusionZone(
                    id: "candidate-\(index)",
                    sceneRect: CGRect(x: frame.midX - 1, y: frame.midY - 1, width: 2, height: 2),
                    in: viewport
                )
            }

        let detached = CourtLabelLayoutResolver.resolve(
            players: [player],
            sceneSize: viewport,
            exclusionZones: otherCandidateCenters
        )

        XCTAssertTrue(detached.isValid)
        let geometry = try XCTUnwrap(detached.geometries[player.id])
        XCTAssertEqual(geometry.placement, .farAbove)
        let connector = try XCTUnwrap(geometry.connector)

        // This zone leaves the detached plate clear but occupies the visual
        // tail that points toward its player. The resolver must reject it.
        let connectorMidpoint = CGPoint(
            x: (connector.start.x + connector.end.x) / 2,
            y: (connector.start.y + connector.end.y) / 2
        )
        let connectorCorridor = exclusionZone(
            id: "chrome-corridor",
            sceneRect: CGRect(
                x: connectorMidpoint.x - 4,
                y: connectorMidpoint.y - 4,
                width: 8,
                height: 8
            ),
            in: viewport
        )
        let blocked = CourtLabelLayoutResolver.resolve(
            players: [player],
            sceneSize: viewport,
            exclusionZones: otherCandidateCenters + [connectorCorridor]
        )

        XCTAssertFalse(blocked.isValid)
        XCTAssertTrue(blocked.issues.contains(.noLegalPlacement(player.id)))
        XCTAssertTrue(blocked.geometries.isEmpty)
    }

    private func exclusionZone(
        id: String,
        sceneRect: CGRect,
        in viewport: CGSize
    ) -> CourtLabelExclusionZone {
        CourtLabelExclusionZone(
            id: id,
            rect: .init(
                x: sceneRect.minX / viewport.width,
                y: sceneRect.minY / viewport.height,
                width: sceneRect.width / viewport.width,
                height: sceneRect.height / viewport.height
            )
        )
    }

    private func loadCoreContent() throws -> ScenarioContent {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let repositoryURL = testFileURL.deletingLastPathComponent().deletingLastPathComponent()
        let url = repositoryURL
            .appendingPathComponent("KannyCoach")
            .appendingPathComponent("Content")
            .appendingPathComponent("Core")
            .appendingPathComponent("core_scenario.json")
        return try ContentLoader().load(from: url)
    }
}
