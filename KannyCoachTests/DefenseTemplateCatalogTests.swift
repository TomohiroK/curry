import Foundation
import XCTest
@testable import KannyCoach

@MainActor
final class DefenseTemplateCatalogTests: XCTestCase {
    private let expectedTemplateIDs = [
        "basic_chase",
        "switch",
        "top_lock",
        "blitz",
        "ice",
        "weak_side"
    ]

    func testDefenseLabUsesTheSixReferenceTemplatesInOrder() {
        XCTAssertEqual(DefenseTemplateCatalog.conceptIDs, expectedTemplateIDs)
        XCTAssertEqual(LearningCatalog.defenseTemplates.map(\.id), expectedTemplateIDs)

        let store = GameStore(difficulty: .normal)
        XCTAssertEqual(store.defenseLabConcepts.map(\.id), expectedTemplateIDs)
    }

    func testEachReferenceTemplateHasAPlayableAndMappedCourtDiagram() throws {
        let content = try loadCoreContent()
        let allFormationIDs = Set(content.formations.map(\.id))

        for descriptor in DefenseTemplateCatalog.templates {
            let patternID = DefensivePatternID(descriptor.conceptID)
            let pattern = try XCTUnwrap(content.defensivePattern(withID: patternID))
            let glossary = try XCTUnwrap(content.glossaryEntry(withID: pattern.glossaryEntryID))
            let previewFormation = try XCTUnwrap(content.formation(withID: descriptor.previewFormationID))

            XCTAssertTrue(pattern.isCompatible(with: previewFormation.id))
            XCTAssertNotNil(pattern.courtDiagram(for: previewFormation.id))
            XCTAssertEqual(glossary.linkedDefensePatternIDs, [patternID])
        }

        for templateID in ["basic_chase", "switch", "blitz", "ice", "weak_side"] {
            let pattern = try XCTUnwrap(content.defensivePattern(withID: DefensivePatternID(templateID)))
            XCTAssertEqual(
                pattern.compatibleFormationIDs,
                allFormationIDs,
                "\(templateID) must have an authored court diagram for every current situation."
            )
        }
    }

    func testReferenceTemplatesAreReachableFromThePlayableDemo() throws {
        var reachable = Set<DefensivePatternID>()

        var normal = try makeMachine(difficulty: .normal)
        reachable.insert(normal.state.activeDefensePatternID)
        _ = try resolve("straight_cut", machine: &normal, at: 0)
        reachable.insert(normal.state.activeDefensePatternID)

        let hard = try makeMachine(difficulty: .hard)
        reachable.insert(hard.state.activeDefensePatternID)

        for cardID in [TacticalCardID("re_screen"), "flare", "ghost_screen"] {
            var machine = try makeMachine(difficulty: .normal)
            let backdoorSettledAt = try resolve("backdoor", machine: &machine, at: 0)
            _ = try resolve(cardID, machine: &machine, at: backdoorSettledAt + 0.1)
            reachable.insert(machine.state.activeDefensePatternID)
        }

        XCTAssertEqual(reachable, Set(expectedTemplateIDs.map { DefensivePatternID($0) }))
    }

    private func makeMachine(difficulty: Difficulty) throws -> GameStateMachine {
        try GameStateMachine(content: loadCoreContent(), difficulty: difficulty)
    }

    @discardableResult
    private func resolve(
        _ cardID: TacticalCardID,
        machine: inout GameStateMachine,
        at start: TimeInterval
    ) throws -> TimeInterval {
        try machine.beginCardReveal()
        try machine.activateCards(at: start)
        let evaluation = try machine.selectCard(cardID, at: start + 0.1)
        let settledAt = start + 0.1 + evaluation.actionDuration + 0.01
        machine.advance(to: settledAt)
        return settledAt
    }

    private func loadCoreContent() throws -> ScenarioContent {
        let testFileURL = URL(fileURLWithPath: #filePath)
        let url = testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("KannyCoach")
            .appendingPathComponent("Content")
            .appendingPathComponent("Core")
            .appendingPathComponent("core_scenario.json")
        return try ContentLoader().load(from: url)
    }
}
