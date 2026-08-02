import XCTest

final class DefenseLabUITests: XCTestCase {
    @MainActor
    func testDefenseLabShowsSixReferenceTemplatesWithPlayableDiagrams() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()

        let defenseLab = app.buttons["守備を学ぶ"]
        XCTAssertTrue(defenseLab.waitForExistence(timeout: 3))
        defenseLab.tap()

        XCTAssertTrue(app.staticTexts["守備テンプレート図鑑"].waitForExistence(timeout: 3))
        let window = app.windows.element(boundBy: 0).frame
        let templates: [(id: String, title: String)] = [
            ("basic_chase", "CHASE"),
            ("switch", "SWITCH"),
            ("top_lock", "TOP LOCK"),
            ("blitz", "BLITZ"),
            ("ice", "ICE"),
            ("weak_side", "WEAK")
        ]

        for template in templates {
            XCTAssertTrue(app.staticTexts[template.title].exists, "Missing \(template.title) in Defense Lab")
            let preview = app.otherElements["defense.template.preview.\(template.id)"].firstMatch
            XCTAssertTrue(preview.waitForExistence(timeout: 1), "Missing diagram for \(template.title)")
            XCTAssertTrue(preview.frame.intersects(window), "Off-screen diagram for \(template.title)")
        }

        record("defense-library-six-templates")
    }

    @MainActor
    private func record(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
