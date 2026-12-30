import XCTest

/// Captures every key screen for visual QA. Each test launches straight into a screen with a
/// deterministic fixture profile (-ui-testing), so the shots are reproducible.
final class ScreenshotTests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    private func launch(_ screen: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-screen", screen] + extra
        app.launch()
        return app
    }

    private func snap(_ app: XCUIApplication, _ name: String, wait: Double = 2.5) {
        Thread.sleep(forTimeInterval: wait)
        let shot = app.screenshot()
        let a = XCTAttachment(screenshot: shot)
        a.name = name
        a.lifetime = .keepAlways
        add(a)
        // also drop a copy on the host so shots survive a later hang/timeout
        let dir = URL(fileURLWithPath: "/tmp/srqa")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? shot.pngRepresentation.write(to: dir.appendingPathComponent(name + ".png"))
    }

    func test01Home() {
        let app = launch("home")
        XCTAssertTrue(app.buttons["play"].waitForExistence(timeout: 10))
        snap(app, "01_home", wait: 3)
    }

    func test02RaceCoastal() {
        let app = launch("race", extra: ["-env", "coastal"])
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 15))
        snap(app, "02_race_coastal", wait: 3)
        app.buttons["pause"].tap()
        XCTAssertTrue(app.buttons["resume"].waitForExistence(timeout: 5))
        snap(app, "02b_pause", wait: 1)
    }

    func test03RaceNeon() {
        let app = launch("race", extra: ["-env", "neon"])
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 15))
        snap(app, "03_race_neon", wait: 3)
    }

    func test04RaceDesert() {
        let app = launch("race", extra: ["-env", "desert"])
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 15))
        snap(app, "04_race_desert", wait: 3)
    }

    func test05RaceDowntownMountain() {
        let app = launch("race", extra: ["-env", "downtown"])
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 15))
        snap(app, "05_race_downtown", wait: 3)
        app.terminate()
        let app2 = launch("race", extra: ["-env", "mountain"])
        XCTAssertTrue(app2.buttons["pause"].waitForExistence(timeout: 15))
        snap(app2, "05b_race_mountain", wait: 3)
    }

    func test06Nitro() {
        let app = launch("nitro", extra: ["-env", "coastal"])
        XCTAssertTrue(app.buttons["nitro"].waitForExistence(timeout: 15))
        snap(app, "06_nitro", wait: 1.2)
    }

    func test99CrashResults() {
        let app = launch("crash", extra: ["-env", "downtown"])
        XCTAssertTrue(app.buttons["retry"].waitForExistence(timeout: 20))
        snap(app, "07_results", wait: 2)
    }

    func test80Garage() {
        let app = launch("garage")
        XCTAssertTrue(app.buttons["back"].waitForExistence(timeout: 10))
        snap(app, "08_garage", wait: 3)
        app.buttons["car_halcyon"].tap()
        snap(app, "08b_garage_halcyon", wait: 2)
        app.segmentedControls.buttons.element(boundBy: 1).tap()
        snap(app, "08c_customize", wait: 2)
    }

    func test01aShop() {
        let app = launch("shop")
        XCTAssertTrue(app.buttons["restore"].waitForExistence(timeout: 10) || app.buttons["back"].exists)
        snap(app, "09_shop", wait: 2)
        app.swipeUp()
        snap(app, "09b_shop_more", wait: 1.5)
    }

    func test01bMissions() {
        let app = launch("missions")
        XCTAssertTrue(app.buttons["back"].waitForExistence(timeout: 10))
        snap(app, "10_missions", wait: 2)
        app.segmentedControls.buttons.element(boundBy: 2).tap()
        snap(app, "10b_achievements", wait: 1.5)
    }

    func test01cDaily() {
        let app = launch("daily")
        XCTAssertTrue(app.buttons["back"].waitForExistence(timeout: 10))
        snap(app, "11_daily", wait: 2)
    }

    func test01dSettings() {
        let app = launch("settings")
        XCTAssertTrue(app.buttons["back"].waitForExistence(timeout: 10))
        snap(app, "12_settings", wait: 2)
    }

    func test01eArabicHome() {
        let app = launch("home", extra: ["-lang", "ar"])
        XCTAssertTrue(app.buttons["play"].waitForExistence(timeout: 10))
        snap(app, "13_ar_home", wait: 6)
    }

    func test81ArabicGarage() {
        let app = launch("garage", extra: ["-lang", "ar"])
        XCTAssertTrue(app.buttons["back"].waitForExistence(timeout: 10))
        snap(app, "14_ar_garage", wait: 4)
    }

    func test01fArabicShop() {
        let app = launch("shop", extra: ["-lang", "ar"])
        XCTAssertTrue(app.buttons["back"].waitForExistence(timeout: 10))
        snap(app, "14b_ar_shop", wait: 2)
    }

    func test01gArabicMissions() {
        let app = launch("missions", extra: ["-lang", "ar"])
        XCTAssertTrue(app.buttons["back"].waitForExistence(timeout: 10))
        snap(app, "14c_ar_missions", wait: 2)
    }

    func test87PlayFromHome() {
        let app = launch("home")
        XCTAssertTrue(app.buttons["play"].waitForExistence(timeout: 10))
        app.buttons["play"].tap()
        XCTAssertTrue(app.buttons["pause"].waitForExistence(timeout: 15))
        snap(app, "15_live_race", wait: 2.5)
    }
}
