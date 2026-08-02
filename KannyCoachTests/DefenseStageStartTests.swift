import Foundation
import XCTest
@testable import KannyCoach

@MainActor
final class DefenseStageStartTests: XCTestCase {
    func testEveryDifficultyHasVerifiedRandomStartCandidates() throws {
        let content = try loadCoreContent()

        for difficulty in Difficulty.allCases {
            let starts = content.defenseStageStarts(for: difficulty)
            XCTAssertFalse(starts.isEmpty, "\(difficulty.rawValue) needs playable start candidates")

            for start in starts {
                XCTAssertTrue(
                    canReachMadeThree(from: start, in: content),
                    "\(start.id) must have at least one path to a made three"
                )
            }
        }
    }

    func testEveryRegisteredStageStartUsesADistinctOffensiveChoiceSet() throws {
        let content = try loadCoreContent()
        let choiceSetBuilder = ChoiceSetBuilder()

        for difficulty in Difficulty.allCases {
            let starts = content.defenseStageStarts(for: difficulty)
            let attackPlans = try starts.map { start -> String in
                let situation = try XCTUnwrap(content.situation(withID: start.situationID))
                let cards = try choiceSetBuilder.orderedCards(for: situation, in: content)
                XCTAssertEqual(cards.count, ChoiceSetBuilder.requiredChoiceCount)
                return cards
                    .map(\.id)
                    .map(\.rawValue)
                    .sorted()
                    .joined(separator: ",")
            }

            XCTAssertEqual(
                Set(attackPlans).count,
                starts.count,
                "Every registered \(difficulty.rawValue) start must expose a distinct authored five-card attack plan."
            )
        }
    }

    func testCompletedPossessionAllowsTheSameRandomStartCandidate() async throws {
        // A deterministic test draw of 0, 0 models the legal production outcome
        // where independent random draws select the same registered candidate.
        let draws = StageStartIndexSequence([0, 0])
        let timing = TacticalPresentationTiming(
            cardRevealDelay: 1_000_000,
            outcomeDwell: 1_000_000,
            madeThreeDwell: 1_000_000
        )
        let store = GameStore(
            difficulty: .normal,
            presentationTiming: timing,
            defenseStageStartIndexPicker: { upperBound in draws.next(upperBound) }
        )

        XCTAssertEqual(store.currentStageNumber, 1)
        XCTAssertEqual(store.state?.currentSituationID, "initial")
        XCTAssertEqual(store.state?.activeDefensePatternID, "basic_chase")
        try await select("backdoor", in: store)
        try await advanceToNextSituation(in: store)
        try await select("relocate", in: store)
        try await advanceToNextSituation(in: store)
        try await select("flare", in: store)

        let reviewReady = await waitUntil { store.presentationStage == .readyForReview }
        XCTAssertTrue(reviewReady)
        store.enterReview()
        store.advanceToNextDefenseStage()
        store.beginSituationBriefing()

        XCTAssertEqual(store.currentStageNumber, 2)
        XCTAssertEqual(store.state?.currentSituationID, "initial")
        XCTAssertEqual(store.state?.activeDefensePatternID, "basic_chase")
        XCTAssertTrue(store.state?.actionHistory.isEmpty ?? false)
        XCTAssertEqual(store.presentationStage, .situationBrief)
    }

    private func canReachMadeThree(
        from start: DefenseStageStart,
        in content: ScenarioContent
    ) -> Bool {
        guard let machine = try? GameStateMachine(
            content: content,
            difficulty: start.difficulty,
            startingSituationID: start.situationID,
            startingDefensePatternID: start.defensivePatternID,
            startingShotClock: start.startingShotClock
        ) else {
            return false
        }
        return canReachMadeThree(machine, depthRemaining: 5)
    }

    private func canReachMadeThree(
        _ machine: GameStateMachine,
        depthRemaining: Int
    ) -> Bool {
        guard depthRemaining > 0, machine.state.phase == .situationPreview else {
            return false
        }

        var revealingMachine = machine
        guard (try? revealingMachine.beginCardReveal()) != nil,
              (try? revealingMachine.activateCards(at: 0)) != nil else {
            return false
        }

        for cardID in revealingMachine.currentCards.map(\.id) {
            var branch = revealingMachine
            guard let evaluation = try? branch.selectCard(cardID, at: 0.1) else {
                continue
            }
            branch.advance(to: 0.1 + evaluation.actionDuration + 0.01)

            if case .cleanShot(.threePoint, _) = evaluation.result {
                return true
            }
            if canReachMadeThree(branch, depthRemaining: depthRemaining - 1) {
                return true
            }
        }
        return false
    }

    private func select(_ cardID: TacticalCardID, in store: GameStore) async throws {
        store.beginSituationBriefing()
        let briefingVisible = await waitUntil { store.presentationStage == .situationBrief }
        XCTAssertTrue(briefingVisible)
        store.continueFromSituationBriefing()
        let optionsVisible = await waitUntil { store.presentationStage == .choosingOption }
        XCTAssertTrue(optionsVisible)
        let card = try XCTUnwrap(store.visibleCards.first { $0.cardID == cardID })
        store.selectCard(card)
    }

    private func advanceToNextSituation(in store: GameStore) async throws {
        let nextSituationVisible = await waitUntil { store.presentationStage == .awaitingNextSituation }
        XCTAssertTrue(nextSituationVisible)
        store.continueToNextSituation()
        let briefingVisible = await waitUntil { store.presentationStage == .situationBrief }
        XCTAssertTrue(briefingVisible)
    }

    private func waitUntil(
        timeout: TimeInterval = 3,
        condition: @escaping @MainActor () -> Bool
    ) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() {
                return true
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        return condition()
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

@MainActor
private final class StageStartIndexSequence {
    private var values: [Int]

    init(_ values: [Int]) {
        self.values = values
    }

    func next(_ upperBound: Int) -> Int {
        guard !values.isEmpty else { return 0 }
        return min(max(0, values.removeFirst()), upperBound - 1)
    }
}
