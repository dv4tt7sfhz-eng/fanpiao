import XCTest

// 像人一样从头点一遍：打开 → 训练 → 记组 → 收工 → 记录 → 排一周 → 关掉重开
final class Walk: XCTestCase {
    let app = XCUIApplication()
    override func setUp() { continueAfterFailure = false }
    private func snap(_ n: String) { let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
    private var slow = false             // 联网的那几步，慢机器要等久一点
    private func tap(_ t: String, _ line: UInt = #line) {
        let b = app.buttons[t].firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: slow ? 60 : 12), "找不到按钮：\(t)", line: line); b.tap()
    }
    // 打开，等开场放完再点
    private func open() { app.launch(); let o = app.staticTexts["今天练什么，打开就知道"]; _ = o.waitForExistence(timeout: 6); for _ in 0..<20 where o.exists && !app.buttons["进去"].exists { usleep(500_000) }; usleep(700_000) }
    private func see(_ t: String, _ line: UInt = #line) {
        let p = NSPredicate(format: "label CONTAINS %@", t)
        XCTAssertTrue(app.descendants(matching: .any).matching(p).firstMatch.waitForExistence(timeout: slow ? 60 : 12), "没看到：\(t)", line: line)
    }
    private func allow() { let b = XCUIApplication(bundleIdentifier: "com.apple.springboard"); for t in ["允许", "Allow"] where b.buttons[t].waitForExistence(timeout: 3) { b.buttons[t].tap(); return } }

    // 第一次进去会先请他排课表，先不排
    private func enter() { if app.buttons["进去"].waitForExistence(timeout: 3) { app.buttons["进去"].tap(); if app.buttons["就这样排"].waitForExistence(timeout: 5) { usleep(600_000); app.buttons["返回"].firstMatch.tap(); usleep(800_000) } } }
    func testA_Walk() {
        open(); XCTAssertTrue(app.buttons["进去"].waitForExistence(timeout: 12)); enter()
        // 今天要是休息日，就挑一套来练
        if app.buttons["开始训练"].waitForExistence(timeout: 6) { app.buttons["开始训练"].tap() } else { tap("今天还是想练"); tap("臀腿") }
        see("第 1 个动作")
        snap("1-训练")
        tap("多一点"); tap("第 1 组做完了"); allow()
        see("第 1 组记好了"); snap("2-歇着")
        // 底下那条：往下翻还在
        tap("底部加 15 秒"); app.swipeUp(); sleep(1); snap("2b-往下翻"); XCTAssertTrue(app.buttons["底部加 15 秒"].isHittable); app.swipeDown()
        tap("多歇 15 秒"); tap("少歇 15 秒"); tap("不歇了")
        tap("第 2 组做完了"); see("第 2 组记好了")
        // 先回去，再接着练，组数还在
        app.buttons["先回去，训练还留着"].tap(); see("已经做了 2 组"); snap("3-练到一半"); tap("接着练")
        see("第 2 组记好了"); tap("不歇了")
        see("第 1 个动作")
    }
    // 2.3：灵动岛和锁屏，五套样子都拍
    func testZ_Lock() {
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard"), log = app.buttons.matching(NSPredicate(format: "label ENDSWITH '组做完了'")).firstMatch
        app.launchArguments = ["-sgWipe"]; open(); enter()
        if app.buttons["开始训练"].waitForExistence(timeout: 6) { app.buttons["开始训练"].tap() } else { tap("今天还是想练"); tap("臀腿") }
        XCTAssertTrue(log.waitForExistence(timeout: 12)); sleep(5); log.tap(); allow(); see("记好了")
        tap("底部加 15 秒"); XCUIDevice.shared.press(.home); sleep(3); snap("t0-灵动岛")
        board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1.2); sleep(2); snap("t0-展开")
        let t0 = Date(); let more = board.buttons["+15"].firstMatch; XCTAssertTrue(more.waitForExistence(timeout: 4)); more.tap(); sleep(6); snap("t0-点了加15")
        func left() -> Int { let t = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH '底部倒计时还有'")).firstMatch; _ = t.waitForExistence(timeout: 6); return Int(t.label.filter(\.isNumber)) ?? -1 }
        XCUIDevice.shared.press(.home); XCUIDevice.shared.appearance = .light
        for n in 0..<5 {
            XCUIDevice.shared.appearance = n % 2 == 0 ? .light : .dark; app.terminate(); app.launchArguments = ["-sgLock", "\(n)"]; open(); tap("接着练")
            if n == 0 { snap("t0-回来还有\(left())秒-过了\(Int(Date().timeIntervalSince(t0)))秒"); tap("完成"); sleep(1); snap("t0-浅色时弹出来的"); app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.28)).tap(); sleep(1); tap("加动作"); sleep(2); snap("t0-浅色时的页"); app.swipeDown(velocity: .fast); sleep(1) }
            // 剩得不多就先不歇了，再记一组，免得拍到一半歇完
            if app.buttons["不歇了"].waitForExistence(timeout: 4) { if n > 0 { app.buttons["不歇了"].tap(); sleep(1) } }
            if !app.buttons["不歇了"].exists { XCTAssertTrue(log.waitForExistence(timeout: 8)); sleep(1); log.tap() }
            tap("底部加 15 秒"); XCUIDevice.shared.press(.home); sleep(4)
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.005)).press(forDuration: 0.1, thenDragTo: board.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.8))); sleep(3); snap("t\(n + 1)-锁屏")
            if n == 4 { let go = board.buttons["开始下一组"].firstMatch; if go.waitForExistence(timeout: 4) { go.tap(); sleep(7); snap("t6-点了开始") } }
            XCUIDevice.shared.press(.home)
        }
        XCUIDevice.shared.appearance = .dark; app.activate(); XCTAssertTrue(log.waitForExistence(timeout: 8), "锁屏上点了开始下一组，应该不歇了"); snap("t7-回来")
    }
    // 2.3：点错了都能退回来；每个动作的「…」
    func testU_Undo() {
        app.launchArguments = ["-sgWipe"]; open(); enter()
        if app.buttons["开始训练"].waitForExistence(timeout: 6) { app.buttons["开始训练"].tap() } else { tap("今天还是想练"); tap("臀腿") }
        XCTAssertTrue(app.buttons["第 1 组做完了"].waitForExistence(timeout: 12)); sleep(5)
        tap("勾上第 1 组"); allow(); see("第 1 组记好了"); snap("u1-勾上"); tap("取消第 1 组的勾"); see("第 1 组的勾取消了"); snap("u2-取消勾"); XCTAssertTrue(app.buttons["第 1 组做完了"].waitForExistence(timeout: 5)); tap("撤回"); see("第 1 组记好了")
        tap("不歇了"); see("第 2 组做完了"); tap("撤回"); see("第 1 组记好了"); tap("不歇了")
        if app.descendants(matching: .any).matching(NSPredicate(format: "label ENDSWITH '个动作，引体向上'")).firstMatch.exists {      // 今天从引体开始：没有重量，递增组不出来，换到有杠铃的那个
            let bar = app.buttons.matching(NSPredicate(format: "label CONTAINS '个动作，杠铃划船'")).firstMatch; app.swipeUp(); sleep(1); bar.tap(); sleep(2)
            if app.buttons["跳过热身"].exists { tap("跳过热身") }; tap("第 1 组做完了"); tap("不歇了"); see("第 2 组做完了") }
        tap("这个动作的更多做法"); sleep(1); snap("u3-菜单"); tap("递增组"); tap("每组加 5 公斤"); see("30 公斤"); snap("u4-递增"); tap("撤回")
        tap("这个动作的更多做法"); tap("排序"); see("换前后"); sleep(1); snap("u5-排序"); tap("好了")
        tap("这个动作的更多做法"); sleep(1); app.swipeUp(); sleep(1); snap("u6-菜单下面"); let kg = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '重量显示'")).firstMatch; XCTAssertTrue(kg.waitForExistence(timeout: 5)); kg.tap(); tap("磅"); see("磅"); sleep(1); snap("u7-磅")
        tap("完成"); tap("练到这里，记下来"); see("点错了，接着练"); snap("u8-练完"); tap("点错了，接着练"); see("第 2 组做完了")
        tap("完成"); tap("不记了，直接退出"); see("这次没记"); snap("u9-没记"); tap("撤回"); see("第 2 组做完了")
    }
    func testB_Finish() {
        app.launchArguments = []
        open()
        enter()
        if app.buttons["接着练"].waitForExistence(timeout: 6) { app.buttons["接着练"].tap() } else if app.buttons["开始训练"].exists { app.buttons["开始训练"].tap() } else { tap("今天还是想练"); tap("臀腿") }
        if app.buttons["不歇了"].waitForExistence(timeout: 3) { app.buttons["不歇了"].tap() }
        let log = app.buttons.matching(NSPredicate(format: "label ENDSWITH '组做完了'")).firstMatch
        XCTAssertTrue(log.waitForExistence(timeout: 8)); log.tap(); allow()
        tap("完成"); snap("5-确认"); tap("练到这里，记下来")
        see("练完了"); snap("6-练完"); tap("好了")
        see("看这次练了什么"); snap("7-今天练完")
        tap("记录"); see("最近练的"); snap("8-记录")
        tap("计划"); press("恢复"); see("今天适合"); snap("9-恢复"); tap("返回")
        press("动作库"); let f = app.textFields.firstMatch; XCTAssertTrue(f.waitForExistence(timeout: 5)); f.tap(); f.typeText("lat"); see("没有找到"); tap("清空"); tap("返回")
        press("AI 重排"); tap("5 天"); tap("膝盖"); tap("排好给我看"); see("排好了，练 5 天"); snap("10-排好"); tap("就用这个"); see("这周练 5 天"); see("现在避开会压到膝盖的动作"); snap("11-新计划")
        // 关掉重开，都还在
        app.terminate(); open()
        tap("计划"); see("这周练 5 天"); tap("记录"); see("最近练的"); snap("12-重开")
    }
    // 准备页是往右滑才开始
    private func slide(_ line: UInt = #line) {
        let b = app.buttons["开始训练"].firstMatch; XCTAssertTrue(b.waitForExistence(timeout: 12), "找不到往右滑", line: line)
        b.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).press(forDuration: 0.1, thenDragTo: b.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5))); usleep(900_000)
    }
    private func press(_ s: String, _ line: UInt = #line) {
        let b = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 12), "找不到：\(s)", line: line)
        let low = app.frame.height - 130   // 底下是标签栏，被挡着的往上推一点再点
        for _ in 0..<8 where !b.isHittable || b.frame.midY > low { app.swipeUp(velocity: .slow) }
        b.tap()
    }
    // 1.1：日历、市场、跟计划、有氧、导入
    func testC_Plan() {
        open(); tap("计划"); tap("下一周"); see("下周练"); snap("20-下周"); tap("上一周")
        tap("日历"); see("竭尽全力"); snap("21-日历")
        tap("市场"); tap("多周计划"); press("从三公里到五公里"); see("第一周"); tap("收藏"); tap("跟着练"); tap("下周一开始"); see("天以后开始"); snap("22-跟计划")
        tap("市场"); tap("收藏"); see("从三公里到五公里")
        let f = app.textFields.firstMatch; f.tap(); f.typeText("宿舍"); press("宿舍徒手练全身"); see("徒手深蹲"); tap("加入我的训练"); see("已经加了"); snap("23-单次训练"); tap("返回")
    }
    func testD_Cardio() {
        open(); tap("计划"); tap("有氧"); see("直接开始"); press("跳绳十组"); see("脚离地"); snap("24-课"); tap("开始")
        see("原地走热身"); tap("下一段"); see("跳，第 1 个"); snap("25-有氧中"); tap("暂停"); tap("结束"); tap("结束，记下来"); see("做完了"); tap("适中"); snap("26-有氧做完"); tap("记下来")
        tap("返回"); tap("返回"); tap("记录"); see("跳绳十组"); snap("27-记录")
    }
    // 1.3：身体、我的
    func testG_Body() {
        open(); enter(); tap("记录"); see("昨晚睡得"); press("昨晚睡得"); tap("几点起增加"); tap("记下来"); see("昨晚睡了"); snap("40-睡觉")
        press("不错"); tap("记一笔"); tap("记体重"); tap("加 1 公斤"); tap("记下来"); see("公斤"); snap("41-体重")
        press("写一条"); let e = app.textViews.firstMatch; XCTAssertTrue(e.waitForExistence(timeout: 6)); e.typeText("今天很顺"); tap("存下来"); see("今天很顺"); snap("42-手记")
        tap("我的"); press("个人情况"); press("半年到两年"); press("膝盖"); see("拼命"); snap("43-个人情况"); tap("返回")
        press("提醒"); app.switches.element(boundBy: 1).tap(); allow(); snap("44-提醒"); tap("返回")
        press("Apple 健康"); tap("连上"); sleep(4); snap("45-健康"); tap("返回"); press("趋势"); see("这四周"); snap("46-趋势")
    }
    // 1.4：训练页新加的：倒数、暂停、单独改一组、连着做、一次加几个
    // 点完等动画走完，和人的速度差不多
    private func go(_ s: String, _ line: UInt = #line) { tap(s, line); usleep(900_000) }
    func testI_Train() {
        open(); enter(); go("计划")
        let d = app.buttons.matching(NSPredicate(format: "label CONTAINS '臀腿' AND NOT label CONTAINS '练完了'")).firstMatch
        if !d.waitForExistence(timeout: 6) { go("下一周") }      // 周五来跑，这周的臀腿已经过去了
        XCTAssertTrue(d.waitForExistence(timeout: 12), "没有还没练的臀腿"); for _ in 0..<5 where d.frame.midY > app.frame.height - 130 { app.swipeUp(velocity: .slow) }; d.tap()
        snap("59-准备"); slide(); fresh(); snap("60-倒数"); see("第 1 组做完了")
        // 倒数还在的时候点哪儿都是「跳过倒数」，等它走完
        let c = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH '倒数'")).firstMatch; sleep(2); for _ in 0..<20 where c.exists { usleep(500_000) }; sleep(1)
        go("更多"); go("暂停"); see("暂停了"); snap("61-暂停"); go("接着练")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '第 3 组'")).firstMatch.tap(); see("改第 3 组"); go("多一点"); snap("62-改一组"); go("改好了")
        go("更多"); go("和下一个连着做"); see("超级组"); go("第 1 组做完了"); allow(); see("超级组"); snap("63-连着做")
        go("更多"); go("再加几个动作"); let f = app.textFields.firstMatch; XCTAssertTrue(f.waitForExistence(timeout: 6)); f.tap(); f.typeText("卧推"); app.buttons.matching(NSPredicate(format: "label CONTAINS '卧推'")).element(boundBy: 0).tap(); usleep(700_000); app.buttons.matching(NSPredicate(format: "label CONTAINS '卧推'")).element(boundBy: 1).tap(); usleep(700_000); snap("64-加动作"); go("加上这 2 个")
        go("完成"); go("不记了，直接退出"); snap("65-退出")
    }
    // 1.6：肌肉人能转、能放大、点得到
    func testJ_Flesh() {
        open(); go("计划"); press("恢复"); see("今天适合"); sleep(2); snap("70-肌肉人")
        press("背阔肌，恢复了"); see("腋下到腰"); sleep(2); snap("71-点名字")
        let m = app.descendants(matching: .any)["肌肉人"].firstMatch; XCTAssertTrue(m.waitForExistence(timeout: 6))
        go("正面"); sleep(2); m.coordinate(withNormalizedOffset: CGVector(dx: 0.44, dy: 0.268)).tap(); see("胸口两大块"); snap("72-点身上")
        m.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.4)).press(forDuration: 0.05, thenDragTo: m.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.4))); sleep(3); snap("73-拖着转")
        m.pinch(withScale: 2, velocity: 2); sleep(1); snap("74-放大"); go("背面"); sleep(2); snap("75-背面"); tap("返回"); see("AI 重排")
    }
    // 1.6：热身、换动作、没练到的先补、忘了点结束
    private func start(_ name: String, _ line: UInt = #line) {
        go("计划"); let d = app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND NOT label CONTAINS '练完了'", name)).firstMatch
        XCTAssertTrue(d.waitForExistence(timeout: 12), "这周没有还没练的\(name)", line: line); for _ in 0..<5 where d.frame.midY > app.frame.height - 130 { app.swipeUp(velocity: .slow) }; d.tap(); slide()
    }
    // 上次有没练到的会先问一句
    private func fresh() { let b = app.buttons["不补了，直接开始"].firstMatch; if b.waitForExistence(timeout: 2) { b.tap(); usleep(700_000) } }
    private func counted() { let c = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH '倒数'")).firstMatch; sleep(2); for _ in 0..<20 where c.exists { usleep(500_000) }; sleep(1) }
    private func begins(_ s: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", s)).firstMatch }
    func testK_Smart() {
        app.launchArguments = ["-sgWipe"]; open(); enter(); app.launchArguments = []
        start("臀腿"); fresh(); see("组做完了"); counted()
        // 改成 60 公斤，热身就出来了
        let kg = app.descendants(matching: .any).matching(NSPredicate(format: "label == '20 公斤'")).firstMatch; XCTAssertTrue(kg.waitForExistence(timeout: 8)); kg.tap()
        let f = app.textFields.firstMatch; XCTAssertTrue(f.waitForExistence(timeout: 6)); f.typeText("60"); go("好了"); see("热身第 1 组"); see("接着 30 公斤 5 次"); snap("80-热身")
        go("热身第 1 组做完了"); allow(); see("热身第 1 组好了"); snap("81-热身歇着"); go("不歇了"); see("热身第 2 组"); go("跳过热身"); see("热身做完了，1 组"); go("第 1 组做完了"); see("第 1 组记好了"); go("不歇了")
        // 被占了，换一个：做过的那组留着
        press("器械被占了"); see("做过的 1 组留着"); see("这个等会儿再做"); snap("82-换动作"); begins("换成").tap(); usleep(900_000); see("第 2 个动作"); snap("83-换好了")
        // 练到这里，剩下的下次先补
        go("完成"); go("练到这里，记下来"); see("好了"); go("好了"); go("返回")
        start("胸肩"); see("没练到。先补上吗"); snap("84-先补"); go("先补上"); see("组做完了"); counted(); see("第 1 个动作"); snap("85-补在前面"); go(begins("第 1 组做完了").exists ? "第 1 组做完了" : "跳过热身"); if begins("第 1 组做完了").exists { go("第 1 组做完了") }
        // 忘了点结束：四十几分钟后打开会问，再久就自己收工
        sleep(2); app.terminate(); app.launchArguments = ["-sgLater", "47"]; open(); see("还在练吗"); snap("86-还在练吗"); go("接着练"); see("第 1 个动作"); sleep(2)
        app.terminate(); app.launchArguments = ["-sgLater", "160"]; open(); see("忘了点结束"); snap("87-自己收工"); go("接着练"); see("第 1 个动作"); snap("88-接着练"); app.launchArguments = []
    }
    // 1.7：会变的课表：排一份 → 说只有半小时 → 练 → 下次怎么变 → 下周三打开，周一周二没来
    func testL_Flow() {
        app.launchArguments = ["-sgWipe"]; open(); enter(); app.launchArguments = []
        go("计划"); press("换成会变的课表"); see("答四个问题就排好"); snap("90-开始前"); go("空手"); see("空手练不到多少背"); go("健身房"); go("5 天"); go("一年多"); snap("91-换了选项"); go("4 天"); go("几个月"); go("就这样排")
        see("第 1 周"); snap("92-课表"); press("这周练够了没有"); see("那块肉越亮"); sleep(2); snap("93-练够了没有"); go("返回")
        // 今天可能是休息：从「我的训练」里点一节
        let d = app.buttons.matching(NSPredicate(format: "label CONTAINS '半身' AND label CONTAINS '个动作'")).firstMatch; XCTAssertTrue(d.waitForExistence(timeout: 12)); for _ in 0..<6 where !d.isHittable || d.frame.midY > app.frame.height - 130 { app.swipeUp(velocity: .slow) }; d.tap()
        see("算上热身"); snap("94-今天的课"); go("只有 30 分钟"); see("就这样练"); see("不用改"); snap("95-半小时"); go("再说一句")
        let f = app.textViews.firstMatch.exists ? app.textViews.firstMatch : app.textFields.firstMatch; XCTAssertTrue(f.waitForExistence(timeout: 6)); f.tap(); f.typeText("只有20分钟，膝盖疼"); go("改给我看"); see("不压膝盖"); snap("96-膝盖疼"); go("就这样练"); see("按你说的改过了"); snap("97-改好了")
        slide(); see("组做完了"); counted(); for _ in 0..<2 { begins("第").tap(); allow(); if app.buttons["不歇了"].waitForExistence(timeout: 4) { app.buttons["不歇了"].tap(); usleep(700_000) } }
        go("完成"); go("练到这里，记下来"); see("下次这样练"); snap("98-下次怎么变"); go("轻松"); usleep(600_000); snap("99-说轻松"); go("好了"); sleep(1)
        // 下周三再打开：周一、周二没来，往后挪
        let c = Calendar(identifier: .gregorian), n = Date(), wd = (c.component(.weekday, from: n) + 5) % 7, noon = c.date(bySettingHour: 12, minute: 0, second: 0, of: c.date(byAdding: .day, value: 7 - wd + 2, to: n)!)!
        app.terminate(); app.launchArguments = ["-sgLater", "\(Int(noon.timeIntervalSince(n) / 60))"]; open(); go("计划"); see("第 2 周"); see("周一、周二没来"); see("后面"); snap("100-没来往后挪"); go("照原来的"); see("今天照原来的练"); snap("101-照原来的"); go("还是改"); see("周一、周二没来"); app.launchArguments = []
    }
    // 1.4：耳机、手表、桌面这几页打得开，训练里撤得回
    func testH_Gear() {
        open(); tap("我的"); press("饭票"); see("吃的交给"); snap("49-饭票"); tap("返回"); press("AirPods"); see("点点头"); snap("50-耳机"); tap("返回"); press("Apple Watch"); see("自动数次数"); tap("返回"); press("放到桌面"); see("怎么放"); snap("51-桌面"); tap("返回")
    }
    func testE_Import() {
        open(); tap("计划"); tap("添加"); tap("拍照或者手写的计划"); tap("打字")
        let e = app.textViews.firstMatch; XCTAssertTrue(e.waitForExistence(timeout: 6)); e.tap(); e.typeText("深蹲 4x8 60kg\n臀推 3x12\n怪动作 3x10"); tap("认一下")
        see("认出了 2 个动作"); see("怪动作"); snap("28-导入"); tap("加进我的训练"); see("开始训练"); see("臀推"); see("换掉了几个动作"); snap("29-导入好了")
    }
    // 1.8：手表数好的一组，歇着的时候点「还能做几次」、看每一次多快
    func testM_Count() {
        app.launchArguments = ["-sgDemo", "-sgPage", "counted"]; app.launch(); see("手表数了 10 次"); snap("m1-歇着")
        tap("还能做 2 次"); XCTAssertTrue(app.buttons["还能做 2 次"].isSelected); tap("还能做 2 次"); XCTAssertFalse(app.buttons["还能做 2 次"].isSelected); tap("还能做三次以上")
        tap("看这一组每一次多快"); see("做到后面慢了"); see("可以再重一点"); snap("m2-每一次"); let two = app.buttons["看第 1 组，10 次"].firstMatch; if !two.isHittable { app.swipeUp() }; two.tap(); see("后面慢了一点点"); snap("m3-第一组"); if !app.buttons["返回"].firstMatch.isHittable { app.swipeDown() }; tap("返回"); tap("不歇了")
        app.terminate(); app.launchArguments = ["-sgDemo", "-sgPage", "watch"]; app.launch(); see("自动数次数"); let m = app.buttons.matching(NSPredicate(format: "label CONTAINS '数得准吗'")).firstMatch; XCTAssertTrue(m.waitForExistence(timeout: 8)); m.tap(); see("先拿别人的数据测过"); snap("m4-数得准吗")
    }
    // 1.9：动作库 → 选部位、器材 → 动作页 → 教程（下一步、停、列表）→ 放大看
    func testN_Moves() {
        app.launchArguments = ["-sgDemo", "-sgPage", "library"]; app.launch(); see("动作库"); see("103 个"); sleep(2); snap("n1-动作库")
        tap("龙门架"); see("22 个"); snap("n1b-龙门架"); tap("固定器械"); see("34 个"); snap("n1c-固定器械"); tap("都行"); tap("胸"); see("16 个"); app.buttons["龙门架"].swipeLeft(); sleep(1); tap("哑铃"); see("3 个"); snap("n2-胸和哑铃"); app.buttons["哑铃"].swipeRight(); sleep(1); tap("都行"); let b = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '卧推，'")).firstMatch; XCTAssertTrue(b.waitForExistence(timeout: 6)); b.tap()
        see("练胸、手臂后侧"); sleep(2); snap("n3-卧推"); tap("一步一步慢慢看"); tap("停一下"); XCTAssertTrue(app.buttons["接着放"].waitForExistence(timeout: 6)); see("先找到这块肉"); snap("n4-找肉"); tap("下一步"); see("肩膀往后往下"); tap("下一步"); see("手腕在手肘正上方"); snap("n5-手腕"); tap("上一步"); see("肩膀往后往下")
        tap("有哪些步"); see("卧推教程"); snap("n6-步"); app.buttons.matching(NSPredicate(format: "label CONTAINS '感觉不对'")).firstMatch.tap(); see("只有手臂酸"); tap("停一下"); snap("n7-感觉不对"); tap("上一步"); see("跟着做一次"); tap("快慢，现在 正常"); XCTAssertTrue(app.buttons["快慢，现在 快一点"].waitForExistence(timeout: 4))
        tap("关掉"); see("练胸、手臂后侧"); tap("放大看"); see("主练"); tap("看那块肉"); sleep(2); XCTAssertTrue(app.buttons["看那块肉"].isSelected); snap("n8-走近看"); tap("自己转"); sleep(2); tap("回到中间"); sleep(1)
        let m = app.otherElements["3D 动作示范"].firstMatch.exists ? app.otherElements["3D 动作示范"].firstMatch : app.descendants(matching: .any)["3D 动作示范"].firstMatch
        m.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.4)).press(forDuration: 0.05, thenDragTo: m.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.4))); sleep(1); snap("n9-拖着转"); tap("关掉")
        tap("最好"); tap("练过"); tap("进步"); tap("怎么做"); app.swipeUp(); see("练到哪些肉"); sleep(1); snap("n10-哪些肉"); tap("返回"); see("动作库")
    }
    // 2.6：找发力感：七步走一遍，跟着数、点酸在哪里、自查
    func testY_Feel() {
        app.launchArguments = ["-sgDemo", "-sgPage", "move", "-sgMove", "pecdeck"]; app.launch(); see("蝴蝶机夹胸"); sleep(2); app.swipeUp(); snap("y0-动作页"); tap("找发力感"); see("先摸到它"); sleep(1); snap("y1-摸")
        tap("下一步"); see("空手先收紧"); tap("跟我数五下"); sleep(7); XCTAssertTrue(app.buttons["跟我数五下"].isEnabled); snap("y2-空手"); tap("下一步"); see("把位置调好"); app.buttons.matching(NSPredicate(format: "label CONTAINS '把手和胸一样高'")).firstMatch.tap(); snap("y3-调好")
        tap("下一步"); see("轻轻试 5 次"); snap("y4-试"); tap("跟着他做"); see("第 1 次"); sleep(3); snap("y4b-停住"); tap("下一步"); see("每一段什么感觉"); app.buttons.matching(NSPredicate(format: "label CONTAINS '最重、最紧'")).firstMatch.tap(); sleep(1); snap("y5-感觉")
        tap("下一步"); see("酸错地方了"); app.buttons.matching(NSPredicate(format: "label CONTAINS '肩膀前面疼'")).firstMatch.tap(); see("这样改"); snap("y6-酸错"); tap("下一步"); see("做完查一下"); for i in 1...3 { let b = app.buttons["第 \(i) 问，做对了"]; XCTAssertTrue(b.waitForExistence(timeout: 6)); b.tap(); sleep(1); XCTAssertTrue(b.isSelected, "第 \(i) 问没点上") }
        see("找到了"); XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '找到了'")).firstMatch.isHittable); snap("y7-自查"); tap("好了"); see("蝴蝶机夹胸")
    }
    // 2.0：教程片子：停、换段、拖到后面、快慢、念给我听、一步一步的老教程、按钮自己藏起来
    func testS_Film() {
        app.launchArguments = ["-sgDemo", "-sgPage", "move", "-sgMove", "dbbench", "filmtools"]; app.launch(); see("哑铃卧推"); sleep(2); snap("s0-动作页"); tap("教程"); see("教程片子"); sleep(1); snap("s1-开头")
        func say(_ t: String) { let e = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", t)).firstMatch; XCTAssertTrue(e.waitForExistence(timeout: 10), t) }
        app.tap(); tap("停一下"); XCTAssertTrue(app.buttons["接着放"].waitForExistence(timeout: 6)); say("双脚踩实"); tap("有哪些段"); see("哑铃卧推教程"); see("念给我听"); sleep(1); snap("s2-有哪些段")
        app.buttons.matching(NSPredicate(format: "label CONTAINS '连起来做一次'")).firstMatch.tap(); sleep(2); say("连起来做一次"); snap("s3-完整做一次"); app.tap(); tap("停一下"); tap("快慢，现在 正常"); XCTAssertTrue(app.buttons["快慢，现在 快一点"].waitForExistence(timeout: 4)); tap("放完再来，开着"); XCTAssertTrue(app.buttons["放完再来，关着"].waitForExistence(timeout: 4))
        tap("有哪些段"); see("念给我听"); app.swipeUp(); let old = app.buttons.matching(NSPredicate(format: "label CONTAINS '一步一步慢慢看'")).firstMatch; XCTAssertTrue(old.waitForExistence(timeout: 6)); old.tap(); see("先找到这块肉"); sleep(1); snap("s4-一步一步"); tap("关掉"); sleep(1); say("教程片子")
        app.tap(); tap("关掉"); see("练胸、手臂后侧")
    }
    // 1.10：随便练：不按课表，选一个就做，加一个接着做，练完自己起名字；手表认动作的开关和说明；新动作的教程
    func testP_Loose() {
        app.launchArguments = ["-sgDemo", "-sgPage", "plan"]; app.launch(); tap("添加"); tap("随便练，做什么记什么"); see("先做哪个"); sleep(1); snap("p1-还没做"); tap("选一个动作")
        func pick(_ s: String) { let f = app.textFields.firstMatch; XCTAssertTrue(f.waitForExistence(timeout: 8)); f.tap(); f.typeText(s); let b = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch; XCTAssertTrue(b.waitForExistence(timeout: 6)); b.tap(); usleep(900_000) }
        pick("哑铃弯举"); tap("第 1 组做完了"); allow(); see("第 1 组记好了"); tap("不歇了"); tap("第 2 组做完了"); see("第 2 组记好了"); tap("不歇了"); see("第 3 组"); snap("p2-做了两组")
        app.buttons["先回去，训练还留着"].tap(); see("做了 2 组"); press("练到一半"); see("第 3 组"); tap("完成"); snap("p3-要结束吗")
        app.terminate(); app.launchArguments = ["-sgDemo", "-sgPage", "loosedone"]; app.launch(); see("练完了"); see("手臂和背"); see("练完吃这个"); snap("p4-练完"); tap("好了")
        app.terminate(); app.launchArguments = ["-sgDemo", "-sgPage", "watch"]; app.launch(); see("自己认动作"); snap("p5-手表"); let m = app.buttons.matching(NSPredicate(format: "label CONTAINS '准吗'")).firstMatch; XCTAssertTrue(m.waitForExistence(timeout: 8)); m.tap(); see("认动作准吗"); app.swipeUp(); app.swipeUp(); snap("p6-认动作准吗")
        app.terminate(); app.launchArguments = ["-sgDemo", "-sgPage", "move", "-sgMove", "dips"]; app.launch(); see("双杠臂屈伸"); tap("教程"); see("教程片子"); sleep(3); snap("p7-双杠教程")
    }
    // AI 连接：空着的样子、连接页、读写开关、排查方法、连着时的动态、整理成一段话
    func testO_AI() {
        slow = true; let srv = "http://127.0.0.1:8791"
        func page(_ p: String, _ more: [String] = []) { app.terminate(); app.launchArguments = ["-sgDemo", "-sgPage", p] + more; app.launch() }
        func post(_ path: String, _ key: String, _ body: [String: Any]) -> String {
            var r = URLRequest(url: URL(string: srv + path)!); r.httpMethod = "POST"; r.httpBody = try! JSONSerialization.data(withJSONObject: body); r.setValue("Bearer " + key, forHTTPHeaderField: "Authorization"); r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            var out = ""; let e = expectation(description: path); URLSession.shared.dataTask(with: r) { d, _, x in out = d.map { String(decoding: $0, as: UTF8.self) } ?? "\(String(describing: x))"; e.fulfill() }.resume(); wait(for: [e], timeout: 20); return out
        }
        page("ainone", ["-sgServer", srv]); see("还没连 AI"); snap("o1-还没连")
        press("连接 AI"); see("发给你信得过的"); sleep(9); snap("o2-连接页")
        // 点一下就发文件，和豆包一样
        tap("连接 Claude，发文件"); XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 60) || app.staticTexts.matching(NSPredicate(format: "label CONTAINS '方案包'")).firstMatch.waitForExistence(timeout: 20)); sleep(3); snap("o3-Claude弹分享"); app.terminate()
        page("ainone", ["-sgServer", srv]); press("连接 AI"); sleep(2); app.swipeLeft(); sleep(1); tap("连接 豆包，发文件"); sleep(8); snap("o5-豆包弹分享"); app.terminate()
        page("ainone", ["-sgServer", srv]); press("连接 AI"); sleep(2); tap("连不上？看排查方法"); see("文件或者地址发错人"); app.swipeUp(); sleep(1); tap("Claude 用连接器连"); see("加到 Claude"); snap("o4-加到Claude")
        let u2 = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH 'http'")).firstMatch; XCTAssertTrue(u2.waitForExistence(timeout: 10)); let k2 = u2.identifier.components(separatedBy: "/").last ?? ""
        let w2 = post("/ai/workout", k2, ["ex": "卧推*3*8*60", "date": "today", "minutes": 40]); XCTAssertTrue(w2.contains("✅"), w2); app.swipeDown(velocity: .fast); sleep(2); tap("关掉"); see("已连接 1 个 AI")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '已经记到上杠' OR label CONTAINS '卧推'")).firstMatch.waitForExistence(timeout: 90) || app.otherElements.matching(NSPredicate(format: "label CONTAINS '已经记到上杠'")).firstMatch.waitForExistence(timeout: 10)); snap("o6-写进来了")
        tap("记录"); tap("撤回"); see("撤回了"); snap("o7-撤回"); tap("返回"); see("已连接 1 个 AI")
        press("设置"); see("能做什么"); snap("o8-开关"); app.swipeUp(); press("全部断开，删掉服务器上的"); tap("断开并删掉"); see("删掉了"); tap("知道了")
        XCTAssertTrue(post("/ai/summary", k2, [:]).contains("作废"))
        page("ailinks"); see("已连接 1 个 AI"); see("帮你改了模板"); snap("o9-连着")
        page("aihelp"); see("连不上"); snap("o10-排查")
        page("aibrief"); see("然后打开一个"); let f = app.textFields.firstMatch.exists ? app.textFields.firstMatch : app.textViews.firstMatch; f.tap(); f.typeText("卧推不涨"); app.swipeUp(); snap("o11-整理成一段话")
    }
    // 1.11：器材、轮着练、改以前的、补记、减重量接着做、左右分开、存进计划、体重目标
    func testQ_More() {
        func page(_ p: String) { app.terminate(); app.launchArguments = ["-sgDemo", "-sgPage", p]; app.launch() }
        func has(_ s: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch }
        page("gyms"); see("你那里有什么"); XCTAssertTrue(has("学校健身房").waitForExistence(timeout: 8)); tap("改学校健身房"); see("杠铃片，有几对"); tap("25 公斤增加"); see("1 对"); snap("q1-器材"); tap("存下来"); XCTAssertTrue(has("杠铃最重").waitForExistence(timeout: 8))
        page("turnset"); see("按顺序点一遍"); tap("改好了"); see("轮着练"); tap("跳过这套"); sleep(1); snap("q2-轮着练")
        page("past"); tap("改这次训练"); see("存下来"); has("深蹲第 1 组").tap(); tap("第 1 组几次增加"); tap("好了"); tap("深蹲加一组"); XCTAssertTrue(has("深蹲第 5 组").waitForExistence(timeout: 6) || has("深蹲第 4 组").exists); snap("q3-改以前的"); tap("存下来"); see("深蹲")
        page("records"); tap("记一笔"); tap("补记力量训练"); see("练的哪一套"); has("都不是").tap(); see("加一个动作"); snap("q4-补记")
        page("versus"); let r = has("第 2 组，"); XCTAssertTrue(r.waitForExistence(timeout: 10)); r.swipeLeft(); see("删掉了第 2 组"); snap("q4b-左滑删掉"); tap("撤回"); see("第 3 组，57.5 公斤，6 次"); r.swipeRight(); see("第 5 组"); snap("q4c-右滑再来一组")
        page("drop"); see("减重量，接着做"); snap("q5-减重量"); page("sides"); see("左边"); snap("q6-左右")
        page("drift"); XCTAssertTrue(app.buttons["存进计划"].waitForExistence(timeout: 10)); snap("q7-存进计划"); app.buttons["存进计划"].tap(); XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '存好了'")).firstMatch.waitForExistence(timeout: 6))
        page("goalset"); tap("就这个"); XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '目标 '")).firstMatch.waitForExistence(timeout: 8)); snap("q8-目标"); page("memos"); see("座椅调到第 4 格，握宽一点"); snap("q9-备注")
    }
    // 照片能拖着转，拖完页面还在原地，该点的照样点得动
    func testR_Turn() {
        func page(_ p: String) { app.terminate(); app.launchArguments = ["-sgDemo", "-sgPage", p]; app.launch() }
        func drag(_ y: CGFloat, _ a: CGFloat, _ b: CGFloat) { let w = app.windows.firstMatch; w.coordinate(withNormalizedOffset: CGVector(dx: a, dy: y)).press(forDuration: 0.03, thenDragTo: w.coordinate(withNormalizedOffset: CGVector(dx: b, dy: y)), withVelocity: .fast, thenHoldForDuration: 0) }
        page("today"); XCTAssertTrue(app.buttons["开始训练"].waitForExistence(timeout: 20)); drag(0.35, 0.8, 0.2); snap("r1-首页往左拖"); XCTAssertTrue(app.buttons["开始训练"].exists); drag(0.35, 0.2, 0.8); snap("r2-首页往右拖")
        app.buttons["开始训练"].tap(); see("第 1 个动作")
        page("plan"); sleep(3); drag(0.3, 0.75, 0.3); snap("r3-计划"); app.swipeUp(velocity: .slow); sleep(1); snap("r4-计划往下翻")
        page("records"); sleep(3); drag(0.3, 0.75, 0.3); snap("r5-记录"); see("今天感觉"); XCTAssertTrue(app.buttons["四周"].firstMatch.isHittable, "拖一下就点进体重了"); page("recovery"); sleep(3); drag(0.45, 0.75, 0.3); snap("r6-肌肉人")
        page("sleep"); sleep(3); drag(0.3, 0.75, 0.3); snap("r7-月亮")
        // 在卡片上拖：转一下，不能点进去；点一下才进去
        page("plan"); let k = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '胸肩三头'")).firstMatch; XCTAssertTrue(k.waitForExistence(timeout: 12)); if k.frame.midY > app.frame.height * 0.8 { app.swipeUp(velocity: .slow); sleep(1) }
        let c = k.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.4)); c.press(forDuration: 0.05, thenDragTo: k.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.4)), withVelocity: .slow, thenHoldForDuration: 0.1); snap("r8-卡片上拖"); sleep(1)
        XCTAssertTrue(app.staticTexts["计划"].firstMatch.exists || app.buttons["计划"].firstMatch.exists); XCTAssertTrue(k.exists && k.isHittable, "拖一下就点进去了")
        k.tap(); sleep(2); snap("r9-点进去"); XCTAssertFalse(k.exists && k.isHittable, "点不进去")
    }
}
