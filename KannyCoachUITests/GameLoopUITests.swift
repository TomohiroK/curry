import Foundation
import XCTest

final class GameLoopUITests: XCTestCase {
    @MainActor
    func testTacticalSelectionShowsShotClock() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        launch(app)

        startGame(in: app)

        let situation = app.otherElements["game.situation.read"].firstMatch
        XCTAssertTrue(situation.waitForExistence(timeout: 3))
        let stoppedClock = app.staticTexts["game.situation.shot-clock"]
        XCTAssertTrue(stoppedClock.waitForExistence(timeout: 1))

        let continueFromSituation = app.buttons["配置を確認して戦術を選ぶ"]
        XCTAssertTrue(continueFromSituation.waitForExistence(timeout: 2))
        continueFromSituation.tap()

        let popup = app.otherElements["game.tactical.popup"]
        XCTAssertTrue(popup.waitForExistence(timeout: 2))
        let shotClock = app.staticTexts["game.tactical.shot-clock"]
        XCTAssertTrue(shotClock.waitForExistence(timeout: 1))
        XCTAssertTrue(shotClock.frame.intersects(app.windows.element(boundBy: 0).frame))
        record("clock-visible-during-tactical-selection")
    }

    @MainActor
    func testDistinctRegisteredStagesPresentDifferentAttackPlans() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-KannyUITestStageStartIndex", "0"]
        app.launch()

        startGame(in: app)
        let firstPlan = try visibleAttackPlan(in: app)

        app.terminate()
        app.launchArguments = ["-KannyUITestStageStartIndex", "10"]
        app.launch()

        startGame(in: app)
        let secondPlan = try visibleAttackPlan(in: app)

        XCTAssertNotEqual(firstPlan, secondPlan)
    }

    @MainActor
    func testShotClockExpiryShowsZeroBeforeReview() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        launch(app)

        startGame(in: app)

        let situation = app.otherElements["game.situation.read"].firstMatch
        XCTAssertTrue(situation.waitForExistence(timeout: 3))
        app.buttons["配置を確認して戦術を選ぶ"].tap()

        let tacticalClock = app.staticTexts["game.tactical.shot-clock"]
        XCTAssertTrue(tacticalClock.waitForExistence(timeout: 3))

        let outcomeClock = app.staticTexts["game.outcome.shot-clock"]
        XCTAssertTrue(outcomeClock.waitForExistence(timeout: 17))
        XCTAssertEqual(outcomeClock.label, "0.0")
        record("shot-clock-zero-result")

        let reviewClock = app.staticTexts["game.review.shot-clock"]
        XCTAssertTrue(reviewClock.waitForExistence(timeout: 4))
        XCTAssertEqual(reviewClock.label, "0.0")
        Thread.sleep(forTimeInterval: 1)
        let reviewPage = app.otherElements["game.review.page"]
        XCTAssertTrue(reviewPage.exists)
        XCTAssertFalse(app.scrollViews["game.review.scroll"].exists)
        XCTAssertGreaterThanOrEqual(reviewPage.frame.height, app.windows.element(boundBy: 0).frame.height * 0.95)
        record("shot-clock-zero-review")
    }

    @MainActor
    func testPossessionReviewPrioritizesTheTacticalBoard() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        launch(app)

        startGame(in: app)
        selectCardThenAdvance("backdoor", in: app)
        selectCardThenAdvance("relocate", in: app)
        selectCard("flare", in: app)

        let reviewPage = app.otherElements["game.review.page"]
        XCTAssertTrue(reviewPage.waitForExistence(timeout: 5))
        XCTAssertFalse(app.scrollViews["game.review.scroll"].exists)

        let replayBoard = app.otherElements["game.review.replay.board"]
        XCTAssertTrue(replayBoard.waitForExistence(timeout: 2))

        let window = app.windows.element(boundBy: 0).frame
        XCTAssertGreaterThanOrEqual(
            replayBoard.frame.height,
            reviewPage.frame.height * 0.78,
            "ボタンや説明ではなく、作戦ボードが振り返り画面の大半を占める必要がある。"
        )
        XCTAssertFalse(app.otherElements["game.review.header"].exists)
        XCTAssertFalse(app.otherElements["game.review.outcome"].exists)
        XCTAssertFalse(app.buttons["game.review.retry"].exists)

        let actionCount = app.staticTexts["game.review.replay.action-count"]
        XCTAssertTrue(actionCount.waitForExistence(timeout: 1))
        XCTAssertNotEqual(actionCount.label, "ACTION 3 / 3")
        XCTAssertFalse(app.buttons["game.review.replay.next"].exists)
        XCTAssertFalse(app.buttons["game.review.continue"].exists)

        let actionTwoVisible = NSPredicate(format: "label == %@", "ACTION 2 / 3")
        if actionCount.label != "ACTION 2 / 3" {
            expectation(for: actionTwoVisible, evaluatedWith: actionCount)
            waitForExpectations(timeout: 4)
        }

        let previousAction = app.buttons["game.review.replay.previous"]
        XCTAssertTrue(previousAction.waitForExistence(timeout: 4))
        XCTAssertTrue(previousAction.frame.intersects(window))
        XCTAssertTrue(app.buttons["game.review.replay"].waitForExistence(timeout: 1))
        XCTAssertTrue(app.buttons["game.review.replay"].frame.intersects(window))

        let continueButton = app.buttons["game.review.continue"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 1))
        XCTAssertTrue(continueButton.frame.intersects(window))

        previousAction.tap()
        XCTAssertTrue(app.staticTexts["リロケート"].waitForExistence(timeout: 1))
        record("08-review-board-first")
    }

    @MainActor
    func testMadeThreeCelebrationShowsCourtBeforeOutcome() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-KannyUITestDifficulty", "easy"]
        app.terminate()
        launch(app)

        startGame(in: app)
        selectCardThenAdvance("backdoor", in: app)
        selectCardThenAdvance("relocate", in: app)

        let situation = app.otherElements["game.situation.read"].firstMatch
        XCTAssertTrue(situation.waitForExistence(timeout: 4))
        let continueFromSituation = app.buttons["配置を確認して戦術を選ぶ"]
        XCTAssertTrue(continueFromSituation.waitForExistence(timeout: 2))
        continueFromSituation.tap()

        let flare = app.buttons["game.tactical.card.flare"]
        XCTAssertTrue(flare.waitForExistence(timeout: 3))
        XCTAssertTrue(flare.isHittable)
        flare.tap()

        let celebration = app.descendants(matching: .any)["game.made-three.celebration"]
        XCTAssertTrue(celebration.waitForExistence(timeout: 1))
        record("09-made-three-release")

        let flareOutcome = app.otherElements["game.outcome.hero"]
        XCTAssertTrue(flareOutcome.waitForExistence(timeout: 3))
        XCTAssertTrue(
            flareOutcome.label.contains("3P成功"),
            "Easy difficulty must resolve the relocate-window flare as a made three: \(flareOutcome.label)"
        )

        let outcome = app.descendants(matching: .any)["game.outcome.hero"]
        XCTAssertTrue(outcome.waitForExistence(timeout: 4))
        record("10-made-three-outcome")
    }

    @MainActor
    func testImprovedAndWorsenedInitialChoicesShowDifferentNextCourts() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        launch(app)

        startGame(in: app)
        selectCard("backdoor", in: app)
        let improvedOutcome = app.otherElements["game.outcome.hero"]
        XCTAssertTrue(
            improvedOutcome.label.contains("局面: 好転"),
            "バックドアを選んだ直後の結果は、次の局面と同じ好転状態でなければならない。"
        )
        let nextSituation = app.buttons["game.outcome.next-situation"]
        XCTAssertTrue(nextSituation.waitForExistence(timeout: 4))
        XCTAssertTrue(nextSituation.isHittable)
        nextSituation.tap()

        let improvedCourt = app.descendants(matching: .any)["game.situation.court.backdoor_lane"]
        XCTAssertTrue(improvedCourt.waitForExistence(timeout: 4))
        let improvedCourtIdentifier = improvedCourt.identifier
        XCTAssertTrue(
            app.descendants(matching: .any)["game.situation.defense-change"].label.contains("局面は好転")
        )
        record("11-improved-next-court")

        app.terminate()
        launch(app)
        startGame(in: app)
        selectCardThenAdvance("straight_cut", in: app)

        let worsenedCourt = app.descendants(matching: .any)["game.situation.court.ice_side"]
        XCTAssertTrue(worsenedCourt.waitForExistence(timeout: 4))
        XCTAssertTrue(
            app.descendants(matching: .any)["game.situation.defense-change"].label.contains("局面は悪化")
        )
        XCTAssertNotEqual(improvedCourtIdentifier, worsenedCourt.identifier)
        record("12-worsened-next-court")
    }

    @MainActor
    func testHomePlayRestartsAnInterruptedPossessionAtPreGameSpotlight() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        launch(app)

        startGame(in: app)
        selectCardThenAdvance("curl", in: app)
        XCTAssertTrue(
            app.descendants(matching: .any)["game.situation.court.curl_denied"].waitForExistence(timeout: 4)
        )

        let home = app.buttons["game.situation.home"]
        XCTAssertTrue(home.waitForExistence(timeout: 2))
        home.tap()

        let homePlay = app.buttons["home.play"]
        XCTAssertTrue(homePlay.waitForExistence(timeout: 3))
        homePlay.tap()

        for _ in 0..<4 {
            let next = app.buttons["game.pregame.next"]
            XCTAssertTrue(next.waitForExistence(timeout: 3))
            next.tap()
        }
        let start = app.buttons["game.pregame.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 3))
        start.tap()

        XCTAssertTrue(app.otherElements["game.situation.read"].firstMatch.waitForExistence(timeout: 3))
        XCTAssertTrue(
            app.descendants(matching: .any)["game.situation.court.wide_pin_down"].waitForExistence(timeout: 3)
        )
        XCTAssertFalse(app.alerts["エラー"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["game.situation.court.curl_denied"].exists)
    }

    @MainActor
    func testReviewContinueUsesTheRandomlyDrawnStageStart() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        // A fixed test draw makes the legal production repeat deterministic.
        app.launchArguments = ["-KannyUITestStageStartIndices", "0,0,0"]
        app.launch()

        startGame(in: app)
        selectCardThenAdvance("backdoor", in: app)
        selectCardThenAdvance("relocate", in: app)
        selectCard("flare", in: app)

        let continueButton = app.buttons["game.review.continue"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 5))
        continueButton.tap()

        XCTAssertTrue(app.otherElements["game.situation.read"].firstMatch.waitForExistence(timeout: 4))
        let stageTwo = app.descendants(matching: .any)["game.situation.stage.2"]
        XCTAssertTrue(stageTwo.waitForExistence(timeout: 2))
        XCTAssertTrue(stageTwo.label.contains("新しい開始守備"))
        XCTAssertTrue(
            app.descendants(matching: .any)["game.situation.court.wide_pin_down"].waitForExistence(timeout: 2)
        )
        let defenseStart = app.descendants(matching: .any)["game.situation.defense-start"]
        XCTAssertTrue(defenseStart.waitForExistence(timeout: 2))
        XCTAssertTrue(defenseStart.label.contains("チェイス"))
        record("13-random-second-defense-stage")
    }

    @MainActor
    func testHighlightToNextChoiceLoop() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        launch(app)
        let homePlay = app.buttons["home.play"]
        XCTAssertTrue(homePlay.waitForExistence(timeout: 3))
        record("01-home")
        homePlay.tap()

        for _ in 0..<4 {
            let next = app.buttons["game.pregame.next"]
            XCTAssertTrue(next.waitForExistence(timeout: 2))
            next.tap()
        }

        let start = app.buttons["game.pregame.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 2))
        record("02-pregame-highlight")
        start.tap()

        let situation = app.otherElements["game.situation.read"].firstMatch
        XCTAssertTrue(situation.waitForExistence(timeout: 3))
        XCTAssertFalse(app.otherElements["game.tactical.popup"].exists)
        XCTAssertGreaterThanOrEqual(situation.frame.height, app.windows.element(boundBy: 0).frame.height * 0.75)
        let stoppedClock = app.staticTexts["game.situation.shot-clock"]
        XCTAssertTrue(stoppedClock.waitForExistence(timeout: 1))
        XCTAssertTrue(stoppedClock.frame.intersects(app.windows.element(boundBy: 0).frame))
        let defenseStart = app.descendants(matching: .any)["game.situation.defense-start"]
        XCTAssertTrue(defenseStart.waitForExistence(timeout: 1))
        XCTAssertTrue(defenseStart.label.contains("開始守備: チェイス"))
        XCTAssertTrue(app.descendants(matching: .any)["game.situation.stage.1"].waitForExistence(timeout: 1))
        let hint = app.buttons["ヒント"]
        XCTAssertTrue(hint.waitForExistence(timeout: 1))
        record("03-initial-situation")

        hint.tap()
        XCTAssertTrue(app.staticTexts["初期セット"].waitForExistence(timeout: 1))
        XCTAssertTrue(app.staticTexts["相手の守備: チェイス"].exists)
        record("03a-initial-hint")
        app.buttons["ヒントを閉じる"].tap()

        let popup = app.otherElements["game.tactical.popup"]
        Thread.sleep(forTimeInterval: 3)
        XCTAssertTrue(situation.exists)
        XCTAssertFalse(popup.exists)
        record("03b-initial-situation-held")

        let continueFromInitialSituation = app.buttons["配置を確認して戦術を選ぶ"]
        XCTAssertTrue(continueFromInitialSituation.waitForExistence(timeout: 1))
        continueFromInitialSituation.tap()

        XCTAssertTrue(popup.waitForExistence(timeout: 2))
        let window = app.windows.element(boundBy: 0).frame
        XCTAssertGreaterThanOrEqual(popup.frame.width, window.width * 0.90)
        XCTAssertGreaterThanOrEqual(popup.frame.height, window.height * 0.80)
        let shotClock = app.staticTexts["game.tactical.shot-clock"]
        XCTAssertTrue(shotClock.waitForExistence(timeout: 1))
        XCTAssertTrue(shotClock.frame.intersects(window))
        XCTAssertEqual(tacticalCardButtons(in: app).count, 5)
        record("04-tactical-options")

        let backdoor = app.buttons["game.tactical.card.backdoor"]
        XCTAssertTrue(backdoor.exists)
        backdoor.tap()

        let outcome = app.descendants(matching: .any)["game.outcome.hero"]
        XCTAssertTrue(outcome.waitForExistence(timeout: 2))
        XCTAssertGreaterThanOrEqual(outcome.frame.width, window.width * 0.50)
        XCTAssertTrue(app.staticTexts["絶妙！"].exists)
        record("05-outcome")

        let nextSituationAction = app.buttons["次のシチュエーションを確認"]
        XCTAssertTrue(nextSituationAction.waitForExistence(timeout: 3))
        XCTAssertTrue(outcome.exists)
        Thread.sleep(forTimeInterval: 3)
        XCTAssertTrue(nextSituationAction.exists)
        XCTAssertFalse(situation.exists)
        record("05b-next-situation-menu")
        nextSituationAction.tap()

        XCTAssertTrue(situation.waitForExistence(timeout: 4))
        XCTAssertFalse(popup.exists)
        let defenseChange = app.descendants(matching: .any)["game.situation.defense-change"]
        XCTAssertTrue(defenseChange.waitForExistence(timeout: 1))
        XCTAssertTrue(defenseChange.label.contains("局面は好転: チェイス から 遅れたリカバリー"))
        XCTAssertTrue(app.descendants(matching: .any)["game.situation.stage.1"].waitForExistence(timeout: 1))
        record("06-next-situation")

        let nextHint = app.buttons["ヒント"]
        XCTAssertTrue(nextHint.waitForExistence(timeout: 1))
        nextHint.tap()
        XCTAssertTrue(app.staticTexts["バックドア後"].waitForExistence(timeout: 1))
        XCTAssertTrue(app.staticTexts["相手の守備: 遅れたリカバリー"].exists)
        record("06a-next-hint")
        app.buttons["ヒントを閉じる"].tap()

        Thread.sleep(forTimeInterval: 3)
        XCTAssertTrue(situation.exists)
        XCTAssertFalse(popup.exists)
        record("06b-next-situation-held")

        let continueFromNextSituation = app.buttons["配置を確認して戦術を選ぶ"]
        XCTAssertTrue(continueFromNextSituation.waitForExistence(timeout: 1))
        continueFromNextSituation.tap()

        XCTAssertTrue(popup.waitForExistence(timeout: 2))
        XCTAssertEqual(tacticalCardButtons(in: app).count, 5)
        XCTAssertTrue(app.descendants(matching: .any)["game.next-action.prompt"].exists)
        record("07-next-tactical-options")
    }

    @MainActor
    private func tacticalCardButtons(in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "game.tactical.card."))
    }

    @MainActor
    private func visibleAttackPlan(in app: XCUIApplication) throws -> String {
        let situation = app.otherElements["game.situation.read"].firstMatch
        XCTAssertTrue(situation.waitForExistence(timeout: 4))
        let continueFromSituation = app.buttons["配置を確認して戦術を選ぶ"]
        XCTAssertTrue(continueFromSituation.waitForExistence(timeout: 2))
        continueFromSituation.tap()

        let popup = app.otherElements["game.tactical.popup"]
        XCTAssertTrue(popup.waitForExistence(timeout: 3))
        let cardIDs = tacticalCardButtons(in: app).allElementsBoundByIndex
            .map(\.identifier)
            .sorted()
        XCTAssertEqual(cardIDs.count, 5)
        return cardIDs.joined(separator: ",")
    }

    @MainActor
    private func launch(_ app: XCUIApplication) {
        app.launchArguments += ["-KannyUITestStageStartIndex", "0"]
        app.launch()
    }

    @MainActor
    private func button(containing label: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
    }

    @MainActor
    private func startGame(in app: XCUIApplication) {
        let homePlay = app.buttons["home.play"]
        XCTAssertTrue(homePlay.waitForExistence(timeout: 3))
        homePlay.tap()

        for _ in 0..<4 {
            let next = app.buttons["game.pregame.next"]
            XCTAssertTrue(next.waitForExistence(timeout: 2))
            next.tap()
        }

        let start = app.buttons["game.pregame.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 2))
        start.tap()
    }

    @MainActor
    private func selectCardThenAdvance(_ cardID: String, in app: XCUIApplication) {
        selectCard(cardID, in: app)

        let nextSituation = app.buttons["game.outcome.next-situation"]
        XCTAssertTrue(nextSituation.waitForExistence(timeout: 4))
        XCTAssertTrue(nextSituation.isHittable)
        nextSituation.tap()
    }

    @MainActor
    private func selectCard(_ cardID: String, in app: XCUIApplication) {
        let situation = app.otherElements["game.situation.read"].firstMatch
        XCTAssertTrue(situation.waitForExistence(timeout: 4))

        let continueFromSituation = app.buttons["配置を確認して戦術を選ぶ"]
        XCTAssertTrue(continueFromSituation.waitForExistence(timeout: 2))
        continueFromSituation.tap()

        let tacticalCard = app.buttons["game.tactical.card.\(cardID)"]
        XCTAssertTrue(tacticalCard.waitForExistence(timeout: 3))
        XCTAssertTrue(tacticalCard.isHittable, "Selected tactical card must own a hittable region: \(tacticalCard.debugDescription)")
        tacticalCard.tap()

        let outcome = app.otherElements["game.outcome.hero"]
        XCTAssertTrue(outcome.waitForExistence(timeout: 3))
        XCTAssertEqual(
            outcome.value as? String,
            cardID,
            "The resolved card must match the tapped card."
        )
    }

    @MainActor
    private func selectOpenCard(_ cardID: String, in app: XCUIApplication) {
        let tacticalCard = app.buttons["game.tactical.card.\(cardID)"]
        XCTAssertTrue(tacticalCard.waitForExistence(timeout: 3))
        XCTAssertTrue(tacticalCard.isHittable)
        tacticalCard.tap()

        let outcome = app.otherElements["game.outcome.hero"]
        XCTAssertTrue(outcome.waitForExistence(timeout: 3))
        XCTAssertEqual(outcome.value as? String, cardID)
    }

    @MainActor
    private func isVisibleOnScreen(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        element.exists && element.frame.intersects(app.windows.element(boundBy: 0).frame)
    }

    @MainActor
    private func record(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
