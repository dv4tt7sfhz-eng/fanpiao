import XCTest

// 像人一样从头点一遍：打开 → 训练 → 记组 → 收工 → 记录 → 排一周 → 关掉重开
final class Walk: XCTestCase {
    let app = XCUIApplication()
    override func setUp() { continueAfterFailure = false }
    private func snap(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
    private func tap(_ t: String, _ line: UInt = #line) {
        let b = app.buttons[t].firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 12), "找不到按钮：\(t)", line: line); b.tap()
    }
    private func see(_ t: String, _ line: UInt = #line) {
        let p = NSPredicate(format: "label CONTAINS %@", t)
        XCTAssertTrue(app.descendants(matching: .any).matching(p).firstMatch.waitForExistence(timeout: 12), "没看到：\(t)", line: line)
    }
    private func allow() { let b = XCUIApplication(bundleIdentifier: "com.apple.springboard"); for t in ["允许", "Allow"] where b.buttons[t].waitForExistence(timeout: 3) { b.buttons[t].tap(); return } }

    func testWalk() {
        app.launch()
        tap("进去")
        // 今天要是休息日，就挑一套来练
        if app.buttons["开始训练"].waitForExistence(timeout: 6) { app.buttons["开始训练"].tap() } else { tap("今天还是想练"); tap("臀腿") }
        see("第 1 个动作")
        snap("1-训练")
        tap("多一点"); tap("第 1 组做完了"); allow()
        see("第 1 组记好了"); snap("2-歇着")
        tap("多歇 30 秒"); tap("不歇了")
        tap("第 2 组做完了"); see("第 2 组记好了")
        // 先回去，再接着练，组数还在
        app.buttons["先回去，训练还留着"].tap(); see("已经做了 2 组"); snap("3-练到一半"); tap("接着练")
        see("第 2 组记好了"); tap("不歇了")
        tap("第 1 个动作，共 \(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '共 9 个'")).count > 0 ? 9 : 7) 个")
    }
    func testFinish() {
        app.launchArguments = []
        app.launch()
        if app.buttons["进去"].waitForExistence(timeout: 5) { app.buttons["进去"].tap() }
        if app.buttons["接着练"].waitForExistence(timeout: 6) { app.buttons["接着练"].tap() } else if app.buttons["开始训练"].exists { app.buttons["开始训练"].tap() } else { tap("今天还是想练"); tap("臀腿") }
        if app.buttons["不歇了"].waitForExistence(timeout: 3) { app.buttons["不歇了"].tap() }
        let log = app.buttons.matching(NSPredicate(format: "label ENDSWITH '组做完了'")).firstMatch
        XCTAssertTrue(log.waitForExistence(timeout: 8)); log.tap(); allow()
        app.buttons.matching(NSPredicate(format: "label CONTAINS '个动作，共'")).firstMatch.tap()
        see("全部动作"); snap("4-全部动作")
        tap("练到这里"); snap("5-确认"); app.buttons.matching(identifier: "练到这里").allElementsBoundByIndex.last!.tap()
        see("练完了"); snap("6-练完"); tap("好了")
        see("看这次练了什么"); snap("7-今天练完")
        tap("记录"); see("最近练的"); snap("8-记录")
        tap("计划"); tap("恢复"); see("今天适合"); snap("9-恢复"); tap("返回")
        tap("动作库"); let f = app.textFields.firstMatch; XCTAssertTrue(f.waitForExistence(timeout: 5)); f.tap(); f.typeText("lat"); see("没有找到这个动作"); tap("清空"); tap("返回")
        tap("让 AI 重排"); tap("5 天"); tap("膝盖"); tap("排好给我看"); see("排好了，练 5 天"); snap("10-排好"); tap("就用这个"); see("这周练 5 天"); see("现在避开会压到膝盖的动作"); snap("11-新计划")
        // 关掉重开，都还在
        app.terminate(); app.launch()
        tap("计划"); see("这周练 5 天"); tap("记录"); see("最近练的"); snap("12-重开")
    }
}
