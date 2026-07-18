import Foundation
import XCTest
@testable import KannyCoach

final class EngineTests: XCTestCase {
    private let initialClock: TimeInterval = 14
    private let clockAccuracy: TimeInterval = 0.000_1

    func testCoreContentIsValidAndEverySituationHasFiveDistinctChoices() throws {
        let content = try loadCoreContent()
        XCTAssertNoThrow(try ContentValidator().validate(content))

        for situation in content.situations {
            XCTAssertEqual(situation.choiceSet.cardIDs.count, ChoiceSetBuilder.requiredChoiceCount)
            XCTAssertEqual(Set(situation.choiceSet.cardIDs).count, ChoiceSetBuilder.requiredChoiceCount)
            XCTAssertTrue(situation.cardRules.contains(where: { $0.contextualRank == 1 }))
            XCTAssertTrue(situation.cardRules.contains(where: { $0.contextualRank == 2 }))
        }
    }

    func testChoiceOrderIsDeterministicAndAllChoicesAreLegal() throws {
        let content = try loadCoreContent()
        let situation = try XCTUnwrap(content.situation(withID: "initial"))
        let builder = ChoiceSetBuilder()

        let firstOrder = try builder.orderedCards(for: situation, in: content).map(\.id)
        let secondOrder = try builder.orderedCards(for: situation, in: content).map(\.id)

        XCTAssertEqual(firstOrder, secondOrder)
        XCTAssertEqual(Set(firstOrder), Set(situation.choiceSet.cardIDs))
    }

    func testPreviewAndRevealDoNotConsumeClockBeforeCardsBecomeActionable() throws {
        var machine = try makeMachine(difficulty: .normal)
        machine.advance(to: 500)
        XCTAssertEqual(machine.state.phase, .situationPreview)
        XCTAssertEqual(machine.state.remainingClock, initialClock, accuracy: clockAccuracy)

        try machine.beginCardReveal()
        machine.advance(to: 700)
        XCTAssertEqual(machine.state.phase, .revealingCards)
        XCTAssertEqual(machine.state.remainingClock, initialClock, accuracy: clockAccuracy)

        try machine.activateCards(at: 700)
        machine.advance(to: 703)
        XCTAssertEqual(machine.state.phase, .decisionActive)
        XCTAssertEqual(machine.state.remainingClock, 11, accuracy: clockAccuracy)
    }

    func testEasyBestPathUsesThreeSituationsBeforeKannyShot() throws {
        var machine = try makeMachine(difficulty: .easy)

        try machine.beginCardReveal()
        try machine.activateCards(at: 0)
        let backdoor = try machine.selectCard("backdoor", at: 4)
        XCTAssertEqual(backdoor.result, .continuation("backdoor_lane"))
        machine.advance(to: 5)
        XCTAssertEqual(machine.state.phase, .situationPreview)
        XCTAssertEqual(machine.state.currentSituationID, "backdoor_lane")
        XCTAssertEqual(machine.state.remainingClock, 9, accuracy: clockAccuracy)

        try machine.beginCardReveal()
        try machine.activateCards(at: 5)
        let relocate = try machine.selectCard("relocate", at: 6)
        XCTAssertEqual(relocate.result, .continuation("relocate_window"))
        machine.advance(to: 6.9)
        XCTAssertEqual(machine.state.phase, .situationPreview)
        XCTAssertEqual(machine.state.currentSituationID, "relocate_window")
        XCTAssertEqual(machine.state.remainingClock, 7.1, accuracy: clockAccuracy)

        try machine.beginCardReveal()
        try machine.activateCards(at: 6.9)
        let flare = try machine.selectCard("flare", at: 7.9)
        XCTAssertEqual(flare.result, .cleanShot(.threePoint, .open))
        machine.advance(to: 8.9)
        XCTAssertEqual(machine.state.phase, .possessionEnded)
        XCTAssertEqual(machine.state.terminalResult, .cleanShot(.threePoint, .open))
        XCTAssertEqual(machine.state.remainingClock, 5.1, accuracy: clockAccuracy)
        XCTAssertEqual(machine.state.reviewRecords.count, 3)
    }

    func testNormalPredictionMatchEscalatesToNamedWorsePattern() throws {
        var machine = try makeMachine(difficulty: .normal)
        try machine.beginCardReveal()
        try machine.activateCards(at: 0)

        let evaluation = try machine.selectCard("pin_down", at: 1)
        XCTAssertEqual(evaluation.result, .worsenedSituation("low_man_loaded", "backdoor_lane"))
        machine.advance(to: 2.1)

        XCTAssertEqual(machine.state.phase, .situationPreview)
        XCTAssertEqual(machine.state.currentSituationID, "backdoor_lane")
        XCTAssertEqual(machine.state.activeDefensePatternID, "low_man_loaded")
        XCTAssertEqual(machine.state.reviewRecords.first?.defensePrediction.predictedActionID, "pin_down")
    }

    func testHardPredictionMatchCanEndPossession() throws {
        var machine = try makeMachine(difficulty: .hard)
        try machine.beginCardReveal()
        try machine.activateCards(at: 0)

        let evaluation = try machine.selectCard("pin_down", at: 1)
        XCTAssertEqual(evaluation.result, .catchDenied)
        machine.advance(to: 2.1)

        XCTAssertEqual(machine.state.phase, .possessionEnded)
        XCTAssertEqual(machine.state.terminalResult, .catchDenied)
    }

    func testHardThirdRankCannotProduceAdvantageousContinuation() throws {
        var machine = try makeMachine(difficulty: .hard)
        try machine.beginCardReveal()
        try machine.activateCards(at: 0)

        let evaluation = try machine.selectCard("curl", at: 1)
        XCTAssertEqual(evaluation.contextualRank, 3)
        XCTAssertEqual(evaluation.result, .turnover(.badTacticalFit))
        machine.advance(to: 2)

        XCTAssertEqual(machine.state.phase, .possessionEnded)
        XCTAssertEqual(machine.state.terminalResult, .turnover(.badTacticalFit))
    }

    func testOutcomeFeedbackSeparatesChoiceQualityFromCourtResult() {
        let evaluation = CardEvaluation(
            cardID: "pin_down",
            contextualRank: 1,
            stars: 5,
            result: .worsenedSituation("low_man_loaded", "backdoor_lane"),
            actionDuration: 1,
            nextSituationID: "backdoor_lane",
            explanationFactIDs: []
        )

        let feedback = TacticalOutcomeFeedback(evaluation: evaluation)

        XCTAssertEqual(feedback.choiceLabel, "絶妙！")
        XCTAssertEqual(feedback.choiceTone, .positive)
        XCTAssertEqual(feedback.situationLabel, "局面: 悪化")
        XCTAssertEqual(feedback.situationTone, .negative)
    }

    func testShotClockExpiresBeforeLateActionCanRelease() throws {
        var machine = try makeMachine(difficulty: .easy)
        try machine.beginCardReveal()
        try machine.activateCards(at: 0)
        _ = try machine.selectCard("backdoor", at: 13.5)
        machine.advance(to: 14.5)

        XCTAssertEqual(machine.state.phase, .possessionEnded)
        XCTAssertEqual(machine.state.terminalResult, .shotClockViolation)
        let review = try XCTUnwrap(machine.state.reviewRecords.first)
        XCTAssertEqual(review.evaluation.result, .shotClockViolation)
        XCTAssertEqual(review.clockBreakdown.decisionElapsed, 13.5, accuracy: clockAccuracy)
        XCTAssertEqual(review.clockBreakdown.actionDuration, 0.5, accuracy: clockAccuracy)
        XCTAssertEqual(review.clockBreakdown.remainingClock, 0, accuracy: clockAccuracy)
    }

    func testValidatorRejectsDuplicateChoice() throws {
        let url = try coreContentURL()
        let source = try String(contentsOf: url, encoding: .utf8)
        let validChoices = "\"cardIDs\": [\"backdoor\", \"pin_down\", \"curl\", \"hold\", \"straight_cut\"]"
        let duplicateChoices = "\"cardIDs\": [\"backdoor\", \"backdoor\", \"curl\", \"hold\", \"straight_cut\"]"
        let invalidSource = source.replacingOccurrences(of: validChoices, with: duplicateChoices)
        XCTAssertNotEqual(source, invalidSource)

        let invalidContent = try JSONDecoder().decode(ScenarioContent.self, from: Data(invalidSource.utf8))
        let issues = ContentValidator().validationIssues(for: invalidContent)
        XCTAssertTrue(issues.contains { issue in
            if case .duplicateChoice(let situationID, let cardID) = issue {
                return situationID == "initial" && cardID == "backdoor"
            }
            return false
        })
    }

    func testTacticalResultRoundTripPreservesTurnoverReason() throws {
        let original = TacticalResult.turnover(.deniedPassingLane)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(TacticalResult.self, from: data)

        XCTAssertEqual(decoded, original)
    }

    private func makeMachine(difficulty: Difficulty) throws -> GameStateMachine {
        try GameStateMachine(content: loadCoreContent(), difficulty: difficulty)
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
