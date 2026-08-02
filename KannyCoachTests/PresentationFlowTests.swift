import Foundation
import XCTest
@testable import KannyCoach

@MainActor
final class PresentationFlowTests: XCTestCase {
    private let testTiming = TacticalPresentationTiming(
        cardRevealDelay: 1_000_000,
        outcomeDwell: 120_000_000
    )

    func testSituationRequiresExplicitConfirmationBeforeInitialAndNextTacticalChoices() async throws {
        let store = makeStore(difficulty: .normal, timing: testTiming)

        store.beginSituationBriefing()

        XCTAssertEqual(store.presentationStage, .situationBrief)
        XCTAssertEqual(store.situationBrief.stageNumber, 1)
        XCTAssertEqual(store.situationTitle, "初期セット")
        XCTAssertEqual(store.defenseTitle, "チェイス")
        XCTAssertNil(store.situationBrief.defenseTransition)
        XCTAssertFalse(store.isClockRunning)
        XCTAssertTrue(store.visibleCards.isEmpty)
        assertFullCourtReadiness(store.situationBriefCourtState)

        try await Task.sleep(nanoseconds: 120_000_000)
        XCTAssertEqual(store.presentationStage, .situationBrief)
        XCTAssertFalse(store.isClockRunning)
        XCTAssertTrue(store.visibleCards.isEmpty)

        store.continueFromSituationBriefing()
        let initialOptionsReady = await waitUntil { store.presentationStage == .choosingOption }
        XCTAssertTrue(initialOptionsReady)
        XCTAssertEqual(store.visibleCards.count, ChoiceSetBuilder.requiredChoiceCount)
        XCTAssertTrue(store.isClockRunning)

        let backdoor = try XCTUnwrap(store.visibleCards.first { $0.cardID == "backdoor" })
        store.selectCard(backdoor)

        XCTAssertEqual(store.presentationStage, .resolvingAction)
        XCTAssertNotNil(store.outcomeHeroFeedback)
        let outcomeVisible = await waitUntil { store.presentationStage == .showingOutcome }
        XCTAssertTrue(outcomeVisible)
        XCTAssertNotNil(store.outcomeHeroFeedback)

        let nextSituationActionVisible = await waitUntil { store.presentationStage == .awaitingNextSituation }
        XCTAssertTrue(nextSituationActionVisible)
        XCTAssertNotNil(store.outcomeHeroFeedback)
        XCTAssertFalse(store.isClockRunning)
        XCTAssertTrue(store.visibleCards.isEmpty)

        try await Task.sleep(nanoseconds: 120_000_000)
        XCTAssertEqual(store.presentationStage, .awaitingNextSituation)

        store.continueToNextSituation()
        let nextSituationVisible = await waitUntil { store.presentationStage == .situationBrief }
        XCTAssertTrue(nextSituationVisible)

        XCTAssertEqual(store.situationTitle, "バックドア後")
        XCTAssertEqual(store.situationBrief.stageNumber, 1)
        XCTAssertEqual(store.defenseTitle, "遅れたリカバリー")
        XCTAssertEqual(
            store.situationBrief.defenseTransition,
            DefensePatternTransition(
                previousDefenseTitle: "チェイス",
                currentDefenseTitle: "遅れたリカバリー",
                transitionState: .improved
            )
        )
        XCTAssertFalse(store.isClockRunning)
        XCTAssertTrue(store.visibleCards.isEmpty)
        assertFullCourtReadiness(store.situationBriefCourtState)

        try await Task.sleep(nanoseconds: 120_000_000)
        XCTAssertEqual(store.presentationStage, .situationBrief)
        XCTAssertFalse(store.isClockRunning)
        XCTAssertTrue(store.visibleCards.isEmpty)

        store.continueFromSituationBriefing()
        let nextOptionsReady = await waitUntil { store.presentationStage == .choosingOption }
        XCTAssertTrue(nextOptionsReady)
        XCTAssertEqual(store.visibleCards.count, ChoiceSetBuilder.requiredChoiceCount)
        XCTAssertTrue(store.isNextActionPromptVisible)
    }

    func testSituationBriefNeverSchedulesTacticalOptions() async throws {
        let store = makeStore(difficulty: .normal, timing: testTiming)

        store.beginSituationBriefing()

        try await Task.sleep(nanoseconds: 300_000_000)

        XCTAssertEqual(store.presentationStage, .situationBrief)
        XCTAssertTrue(store.visibleCards.isEmpty)
        XCTAssertFalse(store.isClockRunning)
    }

    func testRenderedDefendersUseOnlyTheCanonicalCourtDiagram() throws {
        let store = makeStore(difficulty: .normal, timing: testTiming)
        let content = try loadCoreContent()
        let situation = try XCTUnwrap(content.situation(withID: "initial"))
        let formation = try XCTUnwrap(content.formation(withID: situation.formationID))
        let pattern = try XCTUnwrap(content.defensivePattern(withID: "basic_chase"))
        let diagram = try XCTUnwrap(pattern.courtDiagram(for: formation.id))
        let renderedByID = Dictionary(uniqueKeysWithValues: store.courtState.players.map { ($0.id, $0) })

        XCTAssertEqual(store.courtState.players.filter { $0.team == .defense }.count, diagram.placements.count)

        for placement in diagram.placements {
            let rendered = try XCTUnwrap(renderedByID[placement.assignmentID])
            let target = try XCTUnwrap(formation.players.first { $0.role == placement.targetRole })

            XCTAssertEqual(rendered.team, .defense)
            XCTAssertEqual(rendered.position, CourtLayout.displayPoint(from: placement.position))
            XCTAssertEqual(
                rendered.facing,
                CourtLayout.facing(
                    from: placement.position,
                    toward: CourtLayout.point(for: target.spot)
                )
            )
        }
    }

    func testEveryCompatibleDiagramProjectsToTheCanonicalRendererPlayers() throws {
        let content = try loadCoreContent()

        for pattern in content.defensivePatterns {
            for formation in content.formations where pattern.isCompatible(with: formation.id) {
                let diagram = try XCTUnwrap(pattern.courtDiagram(for: formation.id))
                let players = try XCTUnwrap(
                    CourtPresentationBuilder.players(
                        formation: formation,
                        pattern: pattern,
                        ballHandlerRole: .primaryBallHandler
                    ),
                    "Missing renderer projection for \(pattern.id.rawValue).\(formation.id.rawValue)"
                )
                let renderedByID = Dictionary(uniqueKeysWithValues: players.map { ($0.id, $0) })

                XCTAssertEqual(Set(players.map(\.id)).count, players.count)
                XCTAssertEqual(players.filter { $0.team == .offense }.count, formation.players.count)
                XCTAssertEqual(players.filter { $0.team == .defense }.count, diagram.placements.count)

                for placement in diagram.placements {
                    let rendered = try XCTUnwrap(renderedByID[placement.assignmentID])
                    let target = try XCTUnwrap(formation.players.first { $0.role == placement.targetRole })

                    XCTAssertEqual(rendered.team, .defense)
                    XCTAssertEqual(rendered.position, CourtLayout.displayPoint(from: placement.position))
                    XCTAssertEqual(
                        rendered.facing,
                        CourtLayout.facing(
                            from: placement.position,
                            toward: CourtLayout.point(for: target.spot)
                        )
                    )
                }
            }
        }
    }

    func testMadeThreeCelebrationShowsShotBeforeOutcomeFeedback() async throws {
        let timing = TacticalPresentationTiming(
            cardRevealDelay: 1_000_000,
            outcomeDwell: 200_000_000,
            madeThreeDwell: 500_000_000
        )
        let store = makeStore(difficulty: .easy, timing: timing)

        try await choose("backdoor", in: store)
        let firstOutcomeReady = await waitUntil { store.presentationStage == .awaitingNextSituation }
        XCTAssertTrue(firstOutcomeReady)
        store.continueToNextSituation()

        try await choose("relocate", in: store)
        let secondOutcomeReady = await waitUntil { store.presentationStage == .awaitingNextSituation }
        XCTAssertTrue(secondOutcomeReady)
        store.continueToNextSituation()

        try await openCards(in: store)
        let flare = try XCTUnwrap(store.visibleCards.first { $0.cardID == "flare" })
        let preActionKannyPosition = try XCTUnwrap(
            store.courtState.players.first(where: \.isKanny)?.position
        )
        store.selectCard(flare)

        let actionCourt = store.presentedCourtState
        let selectedPath = try XCTUnwrap(actionCourt.movementPaths.first)
        let postActionKannyPosition = try XCTUnwrap(
            actionCourt.players.first(where: \.isKanny)?.position
        )
        XCTAssertNotEqual(postActionKannyPosition, preActionKannyPosition)
        XCTAssertEqual(postActionKannyPosition, selectedPath.points.last)

        let celebrationVisible = await waitUntil { store.presentationStage == .celebratingMadeThree }
        XCTAssertTrue(celebrationVisible)
        XCTAssertTrue(store.isMadeThreeCelebrationVisible)
        XCTAssertTrue(store.isOutcomePresentationVisible)
        XCTAssertNil(store.outcomeHeroFeedback)

        let madeThreeAnimation = try XCTUnwrap(store.presentedCourtState.madeThreeAnimation)
        XCTAssertEqual(madeThreeAnimation.shooterID, "kanny")
        XCTAssertEqual(madeThreeAnimation.variant, .quickRelease)
        XCTAssertEqual(store.score.kannyTeam, 3)

        let outcomeVisible = await waitUntil { store.presentationStage == .showingOutcome }
        XCTAssertTrue(outcomeVisible)
        XCTAssertNotNil(store.outcomeHeroFeedback)
    }

    func testMadeThreeVariantsAreDeterministicAcrossPossessions() {
        XCTAssertEqual(MadeThreeVariant.forPossession(1), .quickRelease)
        XCTAssertEqual(MadeThreeVariant.forPossession(2), .sideStep)
        XCTAssertEqual(MadeThreeVariant.forPossession(3), .highArc)
        XCTAssertEqual(MadeThreeVariant.forPossession(4), .quickRelease)
    }

    func testMadeThreeAnimationUsesTheRenderedKannyID() throws {
        let court = CourtSceneState(
            players: [
                CourtPlayerPresentation(
                    id: "custom-kanny-id",
                    displayName: "KANNY",
                    roleLabel: "シューター",
                    position: .init(x: 0.5, y: 0.3),
                    team: .offense,
                    isKanny: true
                )
            ],
            ball: CourtBallPresentation(position: .init(x: 0.5, y: 0.3), state: .attached)
        )

        let animation = try XCTUnwrap(GameStore.madeThreeAnimation(for: court, possessionNumber: 2))

        XCTAssertEqual(animation.shooterID, "custom-kanny-id")
        XCTAssertEqual(animation.variant, .sideStep)
    }

    func testReviewBuildsReplayBoardsForEveryActionAndTheMadeThreeFinish() async throws {
        let timing = TacticalPresentationTiming(
            cardRevealDelay: 1_000_000,
            outcomeDwell: 1_000_000,
            madeThreeDwell: 1_000_000
        )
        let store = makeStore(difficulty: .easy, timing: timing)

        try await choose("backdoor", in: store)
        let firstTransitionReady = await waitUntil { store.presentationStage == .awaitingNextSituation }
        XCTAssertTrue(firstTransitionReady)
        store.continueToNextSituation()
        try await choose("relocate", in: store)
        let secondTransitionReady = await waitUntil { store.presentationStage == .awaitingNextSituation }
        XCTAssertTrue(secondTransitionReady)
        store.continueToNextSituation()
        try await choose("flare", in: store)
        let reviewReady = await waitUntil { store.presentationStage == .readyForReview }
        XCTAssertTrue(reviewReady)
        store.enterReview()

        let decisions = store.reviewDecisions
        XCTAssertEqual(decisions.count, 3)
        let first = try XCTUnwrap(decisions.first)
        XCTAssertEqual(first.startCourtState.players.count, 10)
        XCTAssertEqual(first.startCourtState.ball.state, .dribbling)
        XCTAssertEqual(first.movementCourtState.movementPaths.count, 1)
        XCTAssertNotEqual(
            first.startCourtState.players.first(where: \.isKanny)?.position,
            first.movementCourtState.players.first(where: \.isKanny)?.position
        )
        XCTAssertEqual(first.resolvedCourtState.players.count, 10)

        let finalDecision = try XCTUnwrap(decisions.last)
        XCTAssertTrue(finalDecision.isMadeThree)
        XCTAssertTrue(finalDecision.endsPossession)
        XCTAssertEqual(finalDecision.resolvedCourtState.players.count, 10)
    }

    func testReviewReplayShowsTheEndPositionForAFailedAction() async throws {
        let timing = TacticalPresentationTiming(
            cardRevealDelay: 1_000_000,
            outcomeDwell: 1_000_000,
            madeThreeDwell: 1_000_000
        )
        let store = GameStore(
            difficulty: .normal,
            presentationTiming: timing,
            defenseStageStartIndexPicker: { _ in 3 }
        )

        try await choose("straight_cut", in: store)
        let reviewReady = await waitUntil { store.presentationStage == .readyForReview }
        XCTAssertTrue(reviewReady)
        store.enterReview()

        let decision = try XCTUnwrap(store.reviewDecisions.first)
        XCTAssertTrue(decision.endsPossession)
        XCTAssertFalse(decision.isMadeThree)
        XCTAssertEqual(decision.resolvedCourtState.ball.state, .loose)
        XCTAssertNotEqual(
            decision.startCourtState.players.first(where: \.isKanny)?.position,
            decision.resolvedCourtState.players.first(where: \.isKanny)?.position
        )
    }

    func testReviewUsesTheSavedSnapshotWithoutDrawingAnotherStageStart() async throws {
        let timing = TacticalPresentationTiming(
            cardRevealDelay: 1_000_000,
            outcomeDwell: 1_000_000,
            madeThreeDwell: 1_000_000
        )
        let drawCounter = StageStartDrawCounter(index: 10)
        let store = GameStore(
            difficulty: .normal,
            presentationTiming: timing,
            defenseStageStartIndexPicker: { upperBound in drawCounter.next(upperBound) }
        )
        XCTAssertEqual(drawCounter.count, 1)

        try await openCards(in: store)
        let selectedCard = try XCTUnwrap(store.visibleCards.first)
        store.selectCard(selectedCard)
        let reviewRecordCreated = await waitUntil { !(store.state?.reviewRecords.isEmpty ?? true) }
        XCTAssertTrue(reviewRecordCreated)

        let record = try XCTUnwrap(store.state?.reviewRecords.first)
        let decision = try XCTUnwrap(store.reviewDecisions.first)
        XCTAssertEqual(drawCounter.count, 1, "Review must not request another stage-start draw")
        XCTAssertEqual(
            decision.startCourtState.players.first(where: \.isKanny)?.position,
            CourtLayout.displayPoint(for: record.snapshot.kannySpot)
        )

        let content = try loadCoreContent()
        let formation = try XCTUnwrap(content.formation(withID: record.snapshot.formationID))
        let expectedBallHandlerID = try XCTUnwrap(
            formation.players.first(where: { $0.role == record.snapshot.ballHandlerRole })?.id
        )
        XCTAssertEqual(decision.startCourtState.ball.ownerID, expectedBallHandlerID)
        XCTAssertEqual(
            decision.startCourtState.players.filter { $0.team == .defense }.map(\.id).sorted(),
            try XCTUnwrap(
                CourtPresentationBuilder.players(
                    formation: formation,
                    pattern: try XCTUnwrap(content.defensivePattern(withID: record.snapshot.defensivePatternID)),
                    ballHandlerRole: record.snapshot.ballHandlerRole
                )
            ).filter { $0.team == .defense }.map(\.id).sorted()
        )
    }

    private func choose(_ cardID: TacticalCardID, in store: GameStore) async throws {
        try await openCards(in: store)
        let card = try XCTUnwrap(store.visibleCards.first { $0.cardID == cardID })
        store.selectCard(card)
    }

    private func makeStore(
        difficulty: Difficulty,
        timing: TacticalPresentationTiming
    ) -> GameStore {
        GameStore(
            difficulty: difficulty,
            presentationTiming: timing,
            defenseStageStartIndexPicker: { _ in 0 }
        )
    }

    private func openCards(in store: GameStore) async throws {
        if store.presentationStage == .idle {
            store.beginSituationBriefing()
        }
        let briefingVisible = await waitUntil { store.presentationStage == .situationBrief }
        XCTAssertTrue(briefingVisible)
        store.continueFromSituationBriefing()
        let optionsVisible = await waitUntil { store.presentationStage == .choosingOption }
        XCTAssertTrue(optionsVisible)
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
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        return condition()
    }

    private func assertFullCourtReadiness(_ court: CourtSceneState) {
        XCTAssertEqual(court.playerLabelMode, .identity)
        XCTAssertFalse(court.dimsNonSpotlightPlayers)
        XCTAssertEqual(court.players.count, 10)
        XCTAssertEqual(court.players.filter { $0.team == .offense }.count, 5)
        XCTAssertEqual(court.players.filter { $0.team == .defense }.count, 5)
        XCTAssertTrue(court.players.contains(where: \.isKanny))
        XCTAssertTrue(court.players.contains(where: \.isBallHandler))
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

@MainActor
private final class StageStartDrawCounter {
    private let index: Int
    private(set) var count = 0

    init(index: Int) {
        self.index = index
    }

    func next(_ upperBound: Int) -> Int {
        count += 1
        return min(max(0, index), upperBound - 1)
    }
}
