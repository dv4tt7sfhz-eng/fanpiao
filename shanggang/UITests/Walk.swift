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

    func testA_Walk() {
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
        see("第 1 个动作")
    }
    func testB_Finish() {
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
        tap("AI 重排"); tap("5 天"); tap("膝盖"); tap("排好给我看"); see("排好了，练 5 天"); snap("10-排好"); tap("就用这个"); see("这周练 5 天"); see("现在避开会压到膝盖的动作"); snap("11-新计划")
        // 关掉重开，都还在
        app.terminate(); app.launch()
        tap("计划"); see("这周练 5 天"); tap("记录"); see("最近练的"); snap("12-重开")
    }
    private func press(_ s: String, _ line: UInt = #line) {
        let b = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 12), "找不到：\(s)", line: line)
        for _ in 0..<8 where !b.isHittable { app.swipeUp(velocity: .slow) }
        b.tap()
    }
    // 1.1：日历、市场、跟计划、有氧、导入
    func testC_Plan() {
        app.launch(); tap("计划"); tap("下一周"); see("下周练"); snap("20-下周"); tap("上一周")
        tap("日历"); see("竭尽全力"); snap("21-日历")
        tap("市场"); tap("多周计划"); press("从三公里到五公里"); see("第一周"); tap("收藏"); tap("跟着练"); tap("下周一开始"); see("天以后开始"); snap("22-跟计划")
        tap("市场"); tap("收藏"); see("从三公里到五公里")
        let f = app.textFields.firstMatch; f.tap(); f.typeText("宿舍"); press("宿舍徒手练全身"); see("徒手深蹲"); tap("加入我的训练"); see("已经加了"); snap("23-单次训练"); tap("返回")
    }
    func testD_Cardio() {
        app.launch(); tap("计划"); tap("有氧"); see("直接开始"); press("跳绳十组"); see("脚离地"); snap("24-课"); tap("开始")
        see("原地走热身"); tap("下一段"); see("跳，第 1 个"); snap("25-有氧中"); tap("暂停"); tap("结束"); tap("结束，记下来"); see("做完了"); tap("适中"); snap("26-有氧做完"); tap("记下来")
        tap("返回"); tap("返回"); tap("记录"); see("跳绳十组"); snap("27-记录")
    }
    // 1.2：吃喝和小组件
    func testF_Eat() {
        app.launch(); tap("吃喝"); see("千卡"); tap("喝一杯，250"); see("250"); tap("记一笔"); tap("食物库"); press("黄焖鸡米饭"); tap("记下来"); see("记好了"); snap("30-记一笔")
        app.swipeDown(velocity: .fast); if app.buttons["记一笔"].firstMatch.isHittable == false { app.swipeDown(velocity: .fast) }
        see("750"); tap("说一句"); let f = app.textViews.firstMatch.exists ? app.textViews.firstMatch : app.textFields.firstMatch; XCTAssertTrue(f.waitForExistence(timeout: 6)); f.tap(); f.typeText("两个鸡蛋，一根香蕉"); see("鸡蛋"); see("香蕉"); snap("31-说一句"); tap("记下来")
        see("千卡"); snap("32-吃喝"); tap("今天"); for _ in 0..<3 { app.swipeUp() }; see("我的小组件"); snap("33-小组件")
        press("改"); app.buttons["拿掉"].firstMatch.tap(); tap("好了"); see("加小组件"); snap("34-改小组件")
    }
    // 1.3：身体、我的
    func testG_Body() {
        app.launch(); tap("记录"); tap("身体"); see("昨晚睡得"); tap("记一下睡觉"); tap("几点起增加"); tap("记下来"); see("昨晚睡了"); snap("40-睡觉")
        tap("不错"); press("记体重"); tap("加 1 公斤"); tap("记下来"); see("公斤"); snap("41-体重")
        press("写一条"); let e = app.textViews.firstMatch; XCTAssertTrue(e.waitForExistence(timeout: 6)); e.typeText("今天很顺"); tap("存下来"); see("今天很顺"); snap("42-手记")
        tap("我的"); press("个人情况"); press("半年到两年"); press("膝盖"); see("拼命"); snap("43-个人情况"); tap("返回")
        press("提醒"); app.switches.element(boundBy: 1).tap(); allow(); snap("44-提醒"); tap("返回")
        press("Apple 健康"); tap("连上"); sleep(4); snap("45-健康"); tap("返回"); press("趋势"); see("这四周"); snap("46-趋势")
    }
    // 1.4：耳机、手表、桌面这几页打得开，训练里撤得回
    func testH_Gear() {
        app.launch(); tap("我的"); press("AirPods"); see("点点头"); snap("50-耳机"); tap("返回"); press("Apple Watch"); see("也能记"); tap("返回"); press("放到桌面"); see("怎么放"); snap("51-桌面"); tap("返回")
    }
    func testE_Import() {
        app.launch(); tap("计划"); tap("添加"); tap("拍照或者手写的计划"); tap("打字")
        let e = app.textViews.firstMatch; XCTAssertTrue(e.waitForExistence(timeout: 6)); e.tap(); e.typeText("深蹲 4x8 60kg\n臀推 3x12\n怪动作 3x10"); tap("认一下")
        see("认出了 2 个动作"); see("怪动作"); snap("28-导入"); tap("加进我的训练"); see("开始训练"); see("臀推"); see("换掉了几个动作"); snap("29-导入好了")
    }
}
