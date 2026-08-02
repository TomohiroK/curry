import Foundation
import XCTest
@testable import KannyCoach

final class SituationTransitionCoverageTests: XCTestCase {
    private struct TransitionExpectation {
        let cardID: TacticalCardID
        let state: SituationTransitionState
        let defensePatternID: DefensivePatternID
        let nextSituationID: SituationID
    }

    private struct SettledChoice {
        let evaluation: CardEvaluation
        let settledAt: TimeInterval
    }

    private enum TransitionCoverageError: Error {
        case unexpectedResult(TacticalCardID)
        case unexpectedSituation(SituationID)
    }

    func testNormalInitialChoicesProduceAuthoredDefenseTransitions() throws {
        let expectations: [TransitionExpectation] = [
            .init(cardID: "backdoor", state: .improved, defensePatternID: "backdoor_late_recovery", nextSituationID: "backdoor_lane"),
            .init(cardID: "pin_down", state: .worsened, defensePatternID: "low_man_loaded", nextSituationID: "screen_loaded"),
            .init(cardID: "curl", state: .worsened, defensePatternID: "face_guard", nextSituationID: "curl_denied"),
            .init(cardID: "hold", state: .stalled, defensePatternID: "flat", nextSituationID: "hold_reset"),
            .init(cardID: "straight_cut", state: .worsened, defensePatternID: "ice", nextSituationID: "ice_side")
        ]

        let resolved = try expectations.map { expectation in
            var machine = try makeMachine()
            _ = try assertTransition(expectation, machine: &machine, at: 0)
            return expectation
        }

        assertVariedCourtStates(resolved)
        try assertDistinctDefenseDiagrams(resolved)
        try assertDistinctNextSituationCourts(resolved)
    }

    func testSuccessfulInitialRouteAlwaysStartsADistinctSecondDefenseStage() throws {
        for difficulty in Difficulty.allCases {
            var machine = try GameStateMachine(content: loadCoreContent(), difficulty: difficulty)
            let firstDefenseID = machine.state.activeDefensePatternID

            let settled = try resolve("backdoor", machine: &machine, at: 0)

            XCTAssertEqual(settled.evaluation.contextualRank, 1)
            XCTAssertEqual(machine.state.currentSituationID, "backdoor_lane")
            XCTAssertEqual(machine.state.activeDefensePatternID, "backdoor_late_recovery")
            XCTAssertNotEqual(
                machine.state.activeDefensePatternID,
                firstDefenseID,
                "The successful first-stage route must open a different second-stage defense for \(difficulty.rawValue)."
            )
            XCTAssertEqual(machine.state.actionHistory.count, 1)
        }
    }

    func testNormalBackdoorChoicesProduceAuthoredDefenseTransitions() throws {
        let expectations: [TransitionExpectation] = [
            .init(cardID: "relocate", state: .improved, defensePatternID: "late_closeout", nextSituationID: "relocate_window"),
            .init(cardID: "re_screen", state: .stalled, defensePatternID: "switch", nextSituationID: "rescreen_switch"),
            .init(cardID: "flare", state: .worsened, defensePatternID: "weak_side", nextSituationID: "flare_help"),
            .init(cardID: "hold", state: .worsened, defensePatternID: "ice", nextSituationID: "hold_ice"),
            .init(cardID: "ghost_screen", state: .worsened, defensePatternID: "blitz", nextSituationID: "ghost_blitz")
        ]

        let resolved = try expectations.map { expectation in
            var (machine, settledAt) = try makeMachineAtBackdoorLane()
            _ = try assertTransition(expectation, machine: &machine, at: settledAt + 0.1)
            return expectation
        }

        assertVariedCourtStates(resolved)
        try assertDistinctDefenseDiagrams(resolved)
        try assertDistinctNextSituationCourts(resolved)
    }

    private func makeMachine() throws -> GameStateMachine {
        try GameStateMachine(content: loadCoreContent(), difficulty: .normal)
    }

    private func makeMachineAtBackdoorLane() throws -> (GameStateMachine, TimeInterval) {
        var machine = try makeMachine()
        let settled = try resolve("backdoor", machine: &machine, at: 0)
        guard machine.state.currentSituationID == "backdoor_lane" else {
            throw TransitionCoverageError.unexpectedSituation(machine.state.currentSituationID)
        }
        return (machine, settled.settledAt)
    }

    private func assertTransition(
        _ expectation: TransitionExpectation,
        machine: inout GameStateMachine,
        at start: TimeInterval
    ) throws -> SettledChoice {
        let settled = try resolve(expectation.cardID, machine: &machine, at: start)

        guard case let .situationTransition(state, patternID, situationID) = settled.evaluation.result else {
            XCTFail("Expected an explicit situation transition for \(expectation.cardID.rawValue)")
            throw TransitionCoverageError.unexpectedResult(expectation.cardID)
        }

        XCTAssertEqual(state, expectation.state)
        XCTAssertEqual(patternID, expectation.defensePatternID)
        XCTAssertEqual(situationID, expectation.nextSituationID)
        XCTAssertEqual(settled.evaluation.nextSituationID, expectation.nextSituationID)
        XCTAssertEqual(machine.state.phase, .situationPreview)
        XCTAssertEqual(machine.state.currentSituationID, expectation.nextSituationID)
        XCTAssertEqual(machine.state.activeDefensePatternID, expectation.defensePatternID)

        let content = try loadCoreContent()
        let situation = try XCTUnwrap(content.situation(withID: expectation.nextSituationID))
        let formation = try XCTUnwrap(content.formation(withID: situation.formationID))
        let defense = try XCTUnwrap(content.defensivePattern(withID: expectation.defensePatternID))
        let players = try XCTUnwrap(
            CourtPresentationBuilder.players(
                formation: formation,
                pattern: defense,
                ballHandlerRole: situation.ballHandlerRole
            ),
            "The selected transition must project a complete court."
        )
        XCTAssertEqual(players.count, 10)

        return settled
    }

    private func resolve(
        _ cardID: TacticalCardID,
        machine: inout GameStateMachine,
        at start: TimeInterval
    ) throws -> SettledChoice {
        XCTAssertEqual(machine.state.phase, .situationPreview)

        try machine.beginCardReveal()
        try machine.activateCards(at: start)
        let selectedAt = start + 0.1
        let evaluation = try machine.selectCard(cardID, at: selectedAt)
        let settledAt = selectedAt + evaluation.actionDuration + 0.01
        machine.advance(to: settledAt)

        return SettledChoice(evaluation: evaluation, settledAt: settledAt)
    }

    private func assertVariedCourtStates(_ expectations: [TransitionExpectation]) {
        XCTAssertEqual(Set(expectations.map(\.state)), Set(SituationTransitionState.allCases))
        XCTAssertEqual(
            Set(expectations.map(\.nextSituationID)).count,
            expectations.count,
            "Every choice must lead to its own next situation rather than only swapping the defensive pattern."
        )
        XCTAssertEqual(
            Set(expectations.map(\.defensePatternID)).count,
            expectations.count,
            "Every selectable action in one situation must lead to a distinct next defensive court."
        )
    }

    private func assertDistinctDefenseDiagrams(_ expectations: [TransitionExpectation]) throws {
        let content = try loadCoreContent()
        let uniquePatternIDs = Set(expectations.map(\.defensePatternID))
        let diagrams = try uniquePatternIDs.map { patternID -> String in
            let expectation = try XCTUnwrap(expectations.first { $0.defensePatternID == patternID })
            let situation = try XCTUnwrap(content.situation(withID: expectation.nextSituationID))
            let pattern = try XCTUnwrap(content.defensivePattern(withID: patternID))
            let diagram = try XCTUnwrap(pattern.courtDiagram(for: situation.formationID))
            return diagram.placements
                .sorted { lhs, rhs in lhs.assignmentID < rhs.assignmentID }
                .map { placement in
                    "\(placement.targetRole.rawValue):\(placement.coverageKind.rawValue):\(placement.isPrimaryCoverage):\(placement.position.x):\(placement.position.y)"
                }
                .joined(separator: "|")
        }

        XCTAssertEqual(
            Set(diagrams).count,
            uniquePatternIDs.count,
            "Different defensive patterns in one situation must not reuse the same court diagram."
        )
    }

    private func assertDistinctNextSituationCourts(_ expectations: [TransitionExpectation]) throws {
        let content = try loadCoreContent()
        let formations = try expectations.map { expectation in
            let situation = try XCTUnwrap(content.situation(withID: expectation.nextSituationID))
            return try XCTUnwrap(content.formation(withID: situation.formationID))
        }
        let offensiveLayouts = formations.map { formation in
            formation.players
                .sorted { $0.role.rawValue < $1.role.rawValue }
                .map { "\($0.role.rawValue):\($0.spot.rawValue)" }
                .joined(separator: "|")
        }

        XCTAssertEqual(
            Set(formations.map(\.id)).count,
            expectations.count,
            "Every choice must resolve to a distinct authored offensive formation."
        )
        XCTAssertEqual(
            Set(offensiveLayouts).count,
            expectations.count,
            "Every next situation must visibly move at least one offensive player on the court."
        )
    }

    private func loadCoreContent() throws -> ScenarioContent {
        try ContentLoader().load(from: coreContentURL())
    }

    private func coreContentURL() -> URL {
        let testFileURL = URL(fileURLWithPath: #filePath)
        return testFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("KannyCoach")
            .appendingPathComponent("Content")
            .appendingPathComponent("Core")
            .appendingPathComponent("core_scenario.json")
    }
}
