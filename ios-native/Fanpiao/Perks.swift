import SwiftUI
import UserNotifications

// MARK: - 5.8 每型专属功能 · 第一批（每型 1–2 个，按方案文档「每型前 5 个最该先做」挑不用改引擎的）
//
// ISTJ 我的饮食规则 · 安静确认   ISFJ 晚安卡（今天我照顾好了自己）   ESTJ 饮食任务清单   ESFJ 聚餐 AA
// ISTP 极简首页                 ISFP 季节主题                         ESTP 连击          ESFP 开心日 · 管饭猫跳舞
// INTJ 方案对比器               INFJ 每周意图                         ENTJ 最大提升点    ENFJ 鼓励语模板
// INTP 专注时吃饭定时器         INFP 管饭猫每周一封信                 ENTP 首页盲盒揭晓  ENFP 重启按钮
// 6.4 第五批在 Perks5.swift。
// 自己的类型的放在首页；「全部专属功能」里 16 型的都能用（MBTI 只是默认）。

enum Perk: String, CaseIterable, Identifiable {
    case rules, quiet, goodnight, tasks, aa, minimal, season, combo, happy, compare, intent, lever, cheer, focus, letter, blindbox, restart
    // 6.1 第二批
    case fixedTier, safeCard, board, shareMenu, toolbox, warmNight, hpBar, sound, surprise, whatIf, futureLetter, countdown, cheerCard, jokes, hug, talkCards, idea
    // 6.2 第三批
    case backupRemind, calmList, gauges, roommates, suppCalc, dailySign, week3s, lot, goalTree, mindful, battlePlan, invite, foodCompare, dreams, guessPrice, tinySteps
    // 6.3 第四批
    case windows, selfCare, dailyTasks, birthdays, cooker, swipeDish, pick30, teaCal, stockOpt, weekQ, milestones, thanks, experiment, moodCal, rareProtein, tried
    // 6.4 第五批
    case statement, gentleWeek, yearGoal, tableEst, rawTable, shops, proteinRush, catDance, costTrend, values, rank, carry, whyNumber, joyJar, challenge, adventure
    // 6.9 第六批（名字、图标这些写在 Perks6.swift 的 meta6 里）
    case reconcile, overOk, overspend, groupOrder, priceCheck, oneTaste, saveWeek, teaFund, cheapest, monthHabit, budgetTip, gentleWords, sandbox, tinyMeal, brainstorm, secretBadges
    // 6.11 第七批（名字、图标这些写在 Perks7.swift 的 meta7 里）
    case eatCount, seasonVeg, outRatio, shareList, priceLog, colorMood, bestMeal, happyScore, decisionLog, gratitude, missReview, friendMenu, weeklyFact, emoEat, freshness, moodBand
    // 6.12 第八批（名字、图标这些写在 Perks8.swift 的 meta8 里）
    case dishNote, saveTips, sundayReview, buddyShift, homeCook, sweets, hungry, themeWeek, drift, energy, brief, noWaste, fewChoices, foodStory, comboLab, weekStory
    // 6.13 第九批（Perks9.swift 的 meta9）
    case yearSheet, sickCare, moneyWhere, afterFeast, lateSnack, plating, dailyDare, softNudge, nutriDetail, halfYear, weekShop, canteenCall, statsWeek, imperfect, reverse, zeal
    // 6.14 第十批（Perks10.swift 的 meta10）
    case samePeriod, warmFood, quarter, festival, lazyWay, slowEat, postWorkout, nightMarket, conflict, idealDay, forecast, restToo, studyFood, oneLine, crossover, monthGoal
    // 6.16 第十一批（Perks11.swift 的 meta11）
    case checkLog, homeTaste, levelUp, snackShelf, typeLog, texture, burnEat, eventDay, tierScore, moodFood, examMode, vote, missPredict, oneGood, debate, weekendOut
    // 6.17 第十二批（Perks12.swift 的 meta12）
    case exactRemind, leftover, dishScore, clubFeast, combos, weatherPick, repeatLast, mukbang, filterLib, soloMeal, athlete, groupBuy, lateFix, moodAppetite, mixDay, freeWeek
    // 6.18 第十三批（Perks13.swift 的 meta13）
    case portionTpl, decide, templates3, dormChallenge, pinyin, takeoutSwap, streetFood, postCard, limits, stressWeek, phaseReview, makeChallenge, easyBreakfast, dailyLine, weekFormat, dailyNew
    var id: String { rawValue }
    var owner: String {
        switch self {
        case .rules, .quiet: return "ISTJ"
        case .goodnight: return "ISFJ"
        case .tasks: return "ESTJ"
        case .aa: return "ESFJ"
        case .minimal: return "ISTP"
        case .season: return "ISFP"
        case .combo: return "ESTP"
        case .happy: return "ESFP"
        case .compare: return "INTJ"
        case .intent: return "INFJ"
        case .lever: return "ENTJ"
        case .cheer: return "ENFJ"
        case .focus: return "INTP"
        case .letter: return "INFP"
        case .blindbox: return "ENTP"
        case .restart: return "ENFP"
        case .fixedTier: return "ISTJ"
        case .safeCard: return "ISFJ"
        case .board: return "ESTJ"
        case .shareMenu: return "ESFJ"
        case .toolbox: return "ISTP"
        case .warmNight: return "ISFP"
        case .hpBar, .sound: return "ESTP"
        case .surprise: return "ESFP"
        case .whatIf: return "INTJ"
        case .futureLetter: return "INFJ"
        case .countdown: return "ENTJ"
        case .cheerCard: return "ENFJ"
        case .jokes: return "INTP"
        case .hug: return "INFP"
        case .talkCards: return "ENTP"
        case .idea: return "ENFP"
        case .backupRemind: return "ISTJ"
        case .calmList: return "ISFJ"
        case .gauges: return "ESTJ"
        case .roommates: return "ESFJ"
        case .suppCalc: return "ISTP"
        case .dailySign: return "ISFP"
        case .week3s: return "ESTP"
        case .lot: return "ESFP"
        case .goalTree: return "INTJ"
        case .mindful: return "INFJ"
        case .battlePlan: return "ENTJ"
        case .invite: return "ENFJ"
        case .foodCompare: return "INTP"
        case .dreams: return "INFP"
        case .guessPrice: return "ENTP"
        case .tinySteps: return "ENFP"
        case .windows: return "ISTJ"
        case .selfCare: return "ISFJ"
        case .dailyTasks: return "ESTJ"
        case .birthdays: return "ESFJ"
        case .cooker: return "ISTP"
        case .swipeDish: return "ISFP"
        case .pick30: return "ESTP"
        case .teaCal: return "ESFP"
        case .stockOpt: return "INTJ"
        case .weekQ: return "INFJ"
        case .milestones: return "ENTJ"
        case .thanks: return "ENFJ"
        case .experiment: return "INTP"
        case .moodCal: return "INFP"
        case .rareProtein: return "ENTP"
        case .tried: return "ENFP"
        case .statement: return "ISTJ"
        case .gentleWeek: return "ISFJ"
        case .yearGoal: return "ESTJ"
        case .tableEst: return "ESFJ"
        case .rawTable: return "ISTP"
        case .shops: return "ISFP"
        case .proteinRush: return "ESTP"
        case .catDance: return "ESFP"
        case .costTrend: return "INTJ"
        case .values: return "INFJ"
        case .rank: return "ENTJ"
        case .carry: return "ENFJ"
        case .whyNumber: return "INTP"
        case .joyJar: return "INFP"
        case .challenge: return "ENTP"
        case .adventure: return "ENFP"
        default: return m6?.owner ?? ""
        }
    }
    var name: String {
        switch self {
        case .rules: return "我的饮食规则"
        case .quiet: return "安静确认"
        case .goodnight: return "晚安卡"
        case .tasks: return "今天的任务"
        case .aa: return "聚餐 AA"
        case .minimal: return "极简首页"
        case .season: return "季节主题"
        case .combo: return "连击"
        case .happy: return "开心日"
        case .compare: return "方案对比"
        case .intent: return "这周的意图"
        case .lever: return "最大提升点"
        case .cheer: return "鼓励一句"
        case .focus: return "专注定时"
        case .letter: return "饭票的信"
        case .blindbox: return "首页盲盒"
        case .restart: return "重新开始"
        case .fixedTier: return "固定档位"
        case .safeCard: return "报平安卡"
        case .board: return "大字看板"
        case .shareMenu: return "一键分享菜单"
        case .toolbox: return "工具箱"
        case .warmNight: return "夜晚暖光"
        case .hpBar: return "蛋白能量条"
        case .sound: return "记录音效"
        case .surprise: return "每日惊喜"
        case .whatIf: return "假如模拟"
        case .futureLetter: return "给一个月后的自己"
        case .countdown: return "目标倒计时"
        case .cheerCard: return "带一句话的分享卡"
        case .jokes: return "冷笑话"
        case .hug: return "写给自己的话"
        case .talkCards: return "饭桌话题卡"
        case .idea: return "今日灵感"
        case .backupRemind: return "备份提醒"
        case .calmList: return "心安清单"
        case .gauges: return "三项指标"
        case .roommates: return "室友口味备忘"
        case .suppCalc: return "补剂计算"
        case .dailySign: return "心情日签"
        case .week3s: return "3 秒周报"
        case .lot: return "抽签吃什么"
        case .goalTree: return "目标拆解树"
        case .mindful: return "1 分钟正念吃饭"
        case .battlePlan: return "作战计划"
        case .invite: return "约饭卡"
        case .foodCompare: return "食物对比"
        case .dreams: return "梦想菜单"
        case .guessPrice: return "猜价格"
        case .tinySteps: return "小目标拆分"
        case .windows: return "常去窗口"
        case .selfCare: return "照顾好自己"
        case .dailyTasks: return "今日任务"
        case .birthdays: return "室友生日"
        case .cooker: return "电锅计时"
        case .swipeDish: return "滑卡选菜"
        case .pick30: return "30 秒选饭"
        case .teaCal: return "奶茶日历"
        case .stockOpt: return "最优囤货"
        case .weekQ: return "一周一问"
        case .milestones: return "里程碑"
        case .thanks: return "感谢卡"
        case .experiment: return "饮食小实验"
        case .moodCal: return "心情颜色日历"
        case .rareProtein: return "冷门高蛋白"
        case .tried: return "尝鲜记录"
        case .statement: return "对账单式周报"
        case .gentleWeek: return "温柔的周日小结"
        case .yearGoal: return "年度目标"
        case .tableEst: return "按桌估热量"
        case .rawTable: return "原始数据表"
        case .shops: return "小店收藏"
        case .proteinRush: return "突击补蛋白"
        case .catDance: return "猜热量"
        case .costTrend: return "蛋白成本趋势"
        case .values: return "我在乎什么"
        case .rank: return "自己的历史排名"
        case .carry: return "带饭清单"
        case .whyNumber: return "为什么是这个数"
        case .joyJar: return "小确幸罐子"
        case .challenge: return "随机挑战"
        case .adventure: return "冒险地图"
        default: return m6?.name ?? ""
        }
    }
    var sub: String {
        switch self {
        case .rules: return "把自己的规矩写下来，首页小票底下提醒"
        case .quiet: return "记好只轻轻震一下，不放动画"
        case .goodnight: return "每晚一句：今天我照顾好了自己"
        case .tasks: return "今天要做的几件事，做完自动勾掉"
        case .aa: return "总价 ÷ 人数，一键发到群里"
        case .minimal: return "首页只剩还差多少蛋白和一个「吃了」"
        case .season: return "春夏秋冬换一套颜色"
        case .combo: return "连着吃够几顿，连击数越来越大"
        case .happy: return "今天开心随便吃：不算超，不提醒"
        case .compare: return "三档并排比：蛋白、热量、钱"
        case .intent: return "每周写一句这周想怎么照顾自己"
        case .lever: return "改哪一个地方效果最大"
        case .cheer: return "几句不给压力的鼓励，一点就发"
        case .focus: return "写代码、看书时开着，到点叫你吃饭"
        case .letter: return "每周日饭票写给你一封信"
        case .blindbox: return "每天第一次打开，翻牌揭晓今天的首页"
        case .restart: return "以前的不算失败，从今天算第一天"
        case .fixedTier: return "早上不用选档，一直用同一档"
        case .safeCard: return "给家里发一张「我吃得很好」"
        case .board: return "四个数字放到最大，一眼看完"
        case .shareMenu: return "室友问吃啥，直接把今天的菜单发过去"
        case .toolbox: return "每元蛋白、奶茶、囤货柜……都在一页"
        case .warmNight: return "晚上 9 点后界面变暖，不刺眼"
        case .hpBar: return "蛋白像游戏血条，一格一格填满"
        case .sound: return "记一下「叮」一声，像游戏得分"
        case .surprise: return "每天打开一句好玩的话，不重复"
        case .whatIf: return "每天多花几块钱，能多吃多少蛋白"
        case .futureLetter: return "写一封信，一个月后饭票拿给你看"
        case .countdown: return "首页显示离目标还有几天"
        case .cheerCard: return "分享卡上写一句给朋友的话"
        case .jokes: return "饭票会讲冷笑话"
        case .hug: return "写几句给自己的话，难过时翻出来看"
        case .talkCards: return "和朋友吃饭时聊的冷知识，点一下翻面"
        case .idea: return "每天一个有意思的吃法"
        case .backupRemind: return "每月提醒备份一次，换手机也不丢"
        case .calmList: return "柜子里的东西还够吃几天，一眼看到"
        case .gauges: return "蛋白、预算、本周吃够，三个表放一起"
        case .roommates: return "记下室友不吃什么，一起点外卖时看"
        case .suppCalc: return "肌酸、蛋白粉、喝水，按体重算"
        case .dailySign: return "每天一张温柔的小卡片，可以存下来"
        case .week3s: return "三个大数字，3 秒看完这周"
        case .lot: return "不知道吃啥就摇一签"
        case .goalTree: return "大目标拆到每周、每天、每一顿"
        case .mindful: return "跟着金色的球呼吸 1 分钟再吃饭"
        case .battlePlan: return "8 周作战计划，每周一个重点"
        case .invite: return "做一张约饭邀请卡发到群里"
        case .foodCompare: return "两样食物比蛋白、热量、每元蛋白"
        case .dreams: return "想吃的先存着，奖励自己时挑一个"
        case .guessPrice: return "猜一份饭多少钱，翻开看答案"
        case .tinySteps: return "大目标拆成每天做得到的小步"
        case .windows: return "常去的食堂窗口和常点的菜，记在一起"
        case .selfCare: return "每天写一句：今天我是怎么照顾自己的"
        case .dailyTasks: return "今天要做的几件事，吃了、记了会自己打勾"
        case .birthdays: return "室友生日那天提醒你约一顿好的"
        case .cooker: return "按电锅功率算煮几分钟，到点提醒"
        case .swipeDish: return "喜欢右滑、不想吃左滑，挑出想吃的"
        case .pick30: return "30 秒倒计时，三选一，不纠结"
        case .teaCal: return "这个月喝了哪几杯奶茶，日历上点一下"
        case .stockOpt: return "预算内怎么囤货蛋白最多"
        case .weekQ: return "每周一个问题，写给自己"
        case .milestones: return "连着记、吃够蛋白的金牌，会转"
        case .thanks: return "谢谢帮你带饭的人，做一张卡发过去"
        case .experiment: return "连续几天做一件事，看看有没有变化"
        case .moodCal: return "最近一个月每天的心情，变成一格格颜色"
        case .rareProtein: return "不常见但很好用的高蛋白，翻开看"
        case .tried: return "尝过的新东西都记下来，打个表情"
        case .statement: return "这 7 天像银行对账单一样一行行列出来"
        case .gentleWeek: return "这周做得好的地方，只说好的"
        case .yearGoal: return "一年想吃够蛋白多少天，看完成了多少"
        case .tableEst: return "聚餐时按整桌菜和人数，估自己吃了多少"
        case .rawTable: return "全部记录一张表，点表头排序，能复制"
        case .shops: return "喜欢的小店和招牌，存成一张张卡片"
        case .proteinRush: return "还差多少蛋白，最便宜的补法一下算好"
        case .catDance: return "看菜猜热量，猜得越准分越高"
        case .costTrend: return "这 30 天每 10 克蛋白花多少钱"
        case .values: return "挑 3 个你最在乎的，放在这里提醒自己"
        case .rank: return "这周在你自己最近 12 周里排第几"
        case .carry: return "帮大家带饭：谁要什么、多少钱、收没收"
        case .whyNumber: return "你的蛋白和热量目标是怎么算出来的"
        case .joyJar: return "开心的小事放进罐子，想看时抽一张"
        case .challenge: return "拉一下，三个转轮拼出今天的挑战"
        case .adventure: return "每记一天走一步，一关一关往前走"
        default: return m6?.sub ?? ""
        }
    }
    var icon: String {
        switch self {
        case .rules: return "list.bullet.clipboard.fill"
        case .quiet: return "speaker.slash.fill"
        case .goodnight: return "moon.zzz.fill"
        case .tasks: return "checklist"
        case .aa: return "person.3.fill"
        case .minimal: return "circle.dashed"
        case .season: return "leaf.fill"
        case .combo: return "flame.fill"
        case .happy: return "party.popper.fill"
        case .compare: return "chart.bar.xaxis"
        case .intent: return "heart.text.square.fill"
        case .lever: return "arrow.up.forward.circle.fill"
        case .cheer: return "hands.clap.fill"
        case .focus: return "timer"
        case .letter: return "envelope.open.fill"
        case .blindbox: return "gift.fill"
        case .restart: return "arrow.counterclockwise.circle.fill"
        case .fixedTier: return "lock.fill"
        case .safeCard: return "house.fill"
        case .board: return "rectangle.grid.2x2.fill"
        case .shareMenu: return "bubble.left.and.bubble.right.fill"
        case .toolbox: return "wrench.and.screwdriver.fill"
        case .warmNight: return "moon.haze.fill"
        case .hpBar: return "bolt.heart.fill"
        case .sound: return "speaker.wave.2.fill"
        case .surprise: return "sparkles"
        case .whatIf: return "function"
        case .futureLetter: return "envelope.badge.fill"
        case .countdown: return "flag.checkered"
        case .cheerCard: return "heart.text.square.fill"
        case .jokes: return "face.smiling.inverse"
        case .hug: return "text.book.closed.fill"
        case .talkCards: return "rectangle.on.rectangle.angled"
        case .idea: return "lightbulb.fill"
        case .backupRemind: return "externaldrive.fill.badge.checkmark"
        case .calmList: return "cabinet.fill"
        case .gauges: return "gauge.with.dots.needle.67percent"
        case .roommates: return "person.2.fill"
        case .suppCalc: return "pills.fill"
        case .dailySign: return "sparkles.rectangle.stack.fill"
        case .week3s: return "3.circle.fill"
        case .lot: return "hand.wave.fill"
        case .goalTree: return "point.3.connected.trianglepath.dotted"
        case .mindful: return "wind"
        case .battlePlan: return "map.fill"
        case .invite: return "envelope.open.fill"
        case .foodCompare: return "chart.bar.fill"
        case .dreams: return "star.fill"
        case .guessPrice: return "yensign.circle.fill"
        case .tinySteps: return "stairs"
        case .windows: return "storefront.fill"
        case .selfCare: return "heart.fill"
        case .dailyTasks: return "checklist"
        case .birthdays: return "gift.fill"
        case .cooker: return "timer"
        case .swipeDish: return "rectangle.stack.fill"
        case .pick30: return "bolt.circle.fill"
        case .teaCal: return "cup.and.saucer.fill"
        case .stockOpt: return "cart.fill"
        case .weekQ: return "questionmark.bubble.fill"
        case .milestones: return "medal.fill"
        case .thanks: return "hands.clap.fill"
        case .experiment: return "flask.fill"
        case .moodCal: return "calendar"
        case .rareProtein: return "leaf.fill"
        case .tried: return "fork.knife.circle.fill"
        case .statement: return "list.bullet.rectangle.portrait.fill"
        case .gentleWeek: return "sun.max.fill"
        case .yearGoal: return "target"
        case .tableEst: return "takeoutbag.and.cup.and.straw.fill"
        case .rawTable: return "tablecells.fill"
        case .shops: return "cup.and.saucer.fill"
        case .proteinRush: return "bolt.fill"
        case .catDance: return "gamecontroller.fill"
        case .costTrend: return "chart.line.downtrend.xyaxis"
        case .values: return "hand.raised.fill"
        case .rank: return "trophy.fill"
        case .carry: return "bag.fill"
        case .whyNumber: return "function"
        case .joyJar: return "sparkle"
        case .challenge: return "dice.fill"
        case .adventure: return "flag.2.crossed.fill"
        default: return m6?.icon ?? ""
        }
    }
    /// 6.2 黑金里所有功能的图标都是金色（以前按类型分黄、粉、紫、青，混在黑金里显得乱）
    var color: UInt32 {
        if Look.gold { return 0xfec500 }
        let s = owner.contains("S"), j = owner.hasSuffix("J")
        return s ? (j ? 0xffd27a : 0xff8a90) : (j ? 0x9a8cff : 0x7fd6c2)
    }
    /// 6.1.1 功能页顶上金色标志里的字（挑意思最贴的一个字 / 词，不是名字的第一个字）
    var glyph: String {
        switch self {
        case .rules: return "规"
        case .quiet: return "静"
        case .goodnight: return "晚"
        case .tasks: return "任"
        case .aa: return "AA"
        case .minimal: return "简"
        case .season: return "季"
        case .combo: return "连"
        case .happy: return "乐"
        case .compare: return "比"
        case .intent: return "意"
        case .lever: return "升"
        case .cheer: return "赞"
        case .focus: return "专"
        case .letter: return "信"
        case .blindbox: return "盲"
        case .restart: return "新"
        case .fixedTier: return "固"
        case .safeCard: return "安"
        case .board: return "大"
        case .shareMenu: return "享"
        case .toolbox: return "工"
        case .warmNight: return "暖"
        case .hpBar: return "HP"
        case .sound: return "叮"
        case .surprise: return "喜"
        case .whatIf: return "if"
        case .futureLetter: return "寄"
        case .countdown: return "GO"
        case .cheerCard: return "心"
        case .jokes: return "哈"
        case .hug: return "己"
        case .talkCards: return "聊"
        case .idea: return "灵"
        case .backupRemind: return "备"
        case .calmList: return "安"
        case .gauges: return "3"
        case .roommates: return "友"
        case .suppCalc: return "剂"
        case .dailySign: return "签"
        case .week3s: return "3s"
        case .lot: return "抽"
        case .goalTree: return "树"
        case .mindful: return "息"
        case .battlePlan: return "8"
        case .invite: return "约"
        case .foodCompare: return "VS"
        case .dreams: return "梦"
        case .guessPrice: return "¥?"
        case .tinySteps: return "步"
        case .windows: return "窗"
        case .selfCare: return "爱"
        case .dailyTasks: return "务"
        case .birthdays: return "寿"
        case .cooker: return "锅"
        case .swipeDish: return "滑"
        case .pick30: return "快"
        case .teaCal: return "茶"
        case .stockOpt: return "优"
        case .weekQ: return "问"
        case .milestones: return "碑"
        case .thanks: return "谢"
        case .experiment: return "验"
        case .moodCal: return "彩"
        case .rareProtein: return "冷"
        case .tried: return "鲜"
        case .statement: return "账"
        case .gentleWeek: return "柔"
        case .yearGoal: return "年"
        case .tableEst: return "桌"
        case .rawTable: return "表"
        case .shops: return "店"
        case .proteinRush: return "冲"
        case .catDance: return "卡"
        case .costTrend: return "价"
        case .values: return "念"
        case .rank: return "冠"
        case .carry: return "带"
        case .whyNumber: return "数"
        case .joyJar: return "幸"
        case .challenge: return "玩"
        case .adventure: return "冒"
        default: return m6?.glyph ?? ""
        }
    }
    /// 只是开关，不用打开一页
    var isToggle: Bool { [.quiet, .minimal, .season, .combo, .blindbox, .warmNight, .hpBar, .sound, .surprise, .jokes, .idea].contains(self) }
    var key: String { "fp.perk.\(rawValue)" }
    /// 开关的默认：是这一型的就开
    var on: Bool {
        if let v = UserDefaults.standard.object(forKey: key) as? Bool { return v }
        return Persona.code == owner
    }
    static func mine() -> [Perk] { allCases.filter { $0.owner == Persona.code } }
}

@MainActor
enum PerkStore {
    static var today: String { AppModel.today }
    static var week: String {
        let c = Calendar(identifier: .iso8601)
        let d = Date()
        return "\(c.component(.yearForWeekOfYear, from: d))-W\(c.component(.weekOfYear, from: d))"
    }
    static var happyToday: Bool { LaunchArgs.has("-fpHappy") || UserDefaults.standard.string(forKey: "fp.happyDay") == today }
    static var rules: [String] {
        get { UserDefaults.standard.stringArray(forKey: "fp.rules") ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: "fp.rules") }
    }
    static var intent: String {
        get { UserDefaults.standard.string(forKey: "fp.intent.\(week)") ?? (LaunchArgs.has("-fpMBTI") ? "这周不熬夜吃夜宵" : "") }
        set { UserDefaults.standard.set(newValue, forKey: "fp.intent.\(week)") }
    }
    static var restartDay: String? { UserDefaults.standard.string(forKey: "fp.restart") }
    static func daysSince(_ d: String) -> Int {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        guard let a = f.date(from: d), let b = f.date(from: today) else { return 1 }
        return (Calendar.current.dateComponents([.day], from: a, to: b).day ?? 0) + 1
    }
}

/// 首页：音乐 + 自己类型的专属功能 + 按需出现的几张小卡
/// 6.1.1 专属功能的弹页放在全局（挂在「今天」页最外层）：首页数据刷新、重建时，打开着的页不会被关掉又弹出来
@MainActor @Observable
final class PerkBus {
    static let shared = PerkBus()
    var open: Perk?
    /// 6.6 从首页那一排的小卡片点开的：页面从那张小卡片里放大出来（从别处打开的不放大）
    var zoomPerk: Perk?
    var all = false
    /// 6.2 「今天不一样」的弹页
    var diff = false
    private init() {
        if LaunchArgs.has("-fpDiff") {
            Task { @MainActor in try? await Task.sleep(for: .milliseconds(1500)); self.diff = true }
        }
        if LaunchArgs.has("-fpPerks") {
            Task { @MainActor in try? await Task.sleep(for: .milliseconds(1500)); self.all = true }
        }
        if let s = LaunchArgs.value("-fpPerk"), let p = Perk(rawValue: s) {
            Task { @MainActor in try? await Task.sleep(for: .milliseconds(1800)); self.open = p }
        }
    }
}

struct PerkSheets: ViewModifier {
    @Environment(AppModel.self) private var model
    @State private var bus = PerkBus.shared
    /// 内容多的功能一打开就是大页（半页只看得到标志），只是开关的用半页
    @State private var detent: PresentationDetent = .large
    func body(content: Content) -> some View {
        content
            .sheet(item: $bus.open) { p in
                Group {
                    if let h = model.home {
                        PerkSheet(perk: p, h: h, d: DayPlan(h, hour: model.hour, skip: [])).environment(model)
                    } else {
                        // 6.3.4 首页数据还没好（刚打开）：先给一块黑底，不出现灰色的空页
                        Color.black.ignoresSafeArea()
                    }
                }
                .presentationDetents([.medium, .large], selection: $detent)
                .modifier(BlackSheet())
                .modifier(PerkZoom(id: "perk-\(p.rawValue)", on: bus.zoomPerk == p))
            }
            .onChange(of: bus.open) { _, p in
                if let p { detent = p.isToggle ? .medium : .large }
                else {
                    // 关的时候页面要缩回那张小卡片：等缩完了再清掉
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(900))
                        if bus.open == nil { bus.zoomPerk = nil }
                    }
                }
            }
            .sheet(isPresented: $bus.all) {
                Group {
                    if let h = model.home { AllPerks(h: h, d: DayPlan(h, hour: model.hour, skip: [])).environment(model) }
                    else { Color.black.ignoresSafeArea() }
                }
                .modifier(BlackSheet())
            }
            .sheet(isPresented: $bus.diff) { DiffSheet().environment(model).presentationDetents([.medium, .large]) }
    }
}

/// 6.6 从小卡片点开的专属功能页：从那张卡片里放大出来；别处打开的照常从下面推上来
private struct PerkZoom: ViewModifier {
    let id: String
    let on: Bool
    func body(content: Content) -> some View {
        if on { content.zoomFrom(id) } else { content }
    }
}

/// ENTP 每天换首页：今天是哪一种
struct HomeRotate { let name: String; let keep: () -> Void; let next: () -> Void }

struct HSPerks: View {
    @Environment(AppModel.self) private var model
    @Environment(\.warmUI) private var warm
    let h: HomeVM
    let d: DayPlan
    /// 6.29 首页前几行的层次：音乐那一排、下面的信各用哪一层，整块淡多少
    var chipTier: WarmTier? = nil
    var bannerTier: WarmTier? = nil
    var dim: Double = 1
    /// 6.33.2 ENTP 每天换首页：今天是哪一种、留着、换一个（也收成这一排里的一颗）
    var rotate: HomeRotate? = nil
    @State private var bus = PerkBus.shared
    /// 今天点开过哪几条（点开过就不再亮点）："2026-12-22|letter,idea"
    @AppStorage("fp.noteSeen") private var seen = ""
    @State private var tick = 0
    @AppStorage("fp.restart") private var restart = ""
    @AppStorage("fp.happyDay") private var happy = ""

    var body: some View {
        let news = warm ? notes : []
        // 已经在提醒里的那几样，后面不再重复出现一颗
        let mine = Perk.mine().filter { p in !p.isToggle && !news.contains { $0.perk == p } }
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    // 6.33 AI 排饭放第一个
                    Button { model.route = .aiPlan } label: {
                        Label("AI 排饭", systemImage: "wand.and.stars").font(.system(size: 13, weight: .heavy)).foregroundStyle(warm ? Warm.ink : .white)
                            .padding(.horizontal, 14).frame(height: 44).glassCard(cornerRadius: 22, interactive: true)
                    }
                    .buttonStyle(.press(0.95))
                    if warm { HSDiffButton(compact: true); HSHerPill() }
                    // 6.33.2 信、灵感、规则这些以前各占一整行，现在都是这一排里的小按钮，没看过的亮一颗点
                    ForEach(news) { n in notePill(n) }
                    MusicPill().frame(width: 196)
                    ForEach(mine) { p in chip(p) }
                    Button { bus.all = true } label: {
                        Label("专属功能", systemImage: warm ? "square.stack" : "sparkles").font(.system(size: 13, weight: .heavy)).foregroundStyle(warm ? Warm.ink : .white)
                            .padding(.horizontal, 14).frame(height: 44).glassCard(cornerRadius: 22, interactive: true)
                    }
                    .buttonStyle(.press(0.95))
                    // 6.2 「今天不一样」也放进这一排（没选的时候）
                    if !warm { HSDiffButton(compact: true) }
                    if let r = rotate, warm { rotatePill(r) }
                }
                .padding(.horizontal, 1)
            }
            .scrollClipDisabled()
            .environment(\.warmTier, chipTier)
            if !warm {
                Group {
                    banners
                    // 6.1 第二批：能量条、每日惊喜、目标倒计时、一个月后的信、今日灵感
                    HSPerks2(h: h, open: $bus.open)
                }
                .environment(\.warmTier, bannerTier)
            }
        }
        .opacity(dim)
        .onAppear { AppModelRef.model = model }
    }

    // ---------- 6.33.2 首页上面固定 3 行：以前的横条都收成小按钮 ----------

    private struct Note: Identifiable { let id: String; let icon: String; let title: String; var perk: Perk? = nil; var dot = true; var act: (() -> Void)? = nil }

    private func isSeen(_ id: String) -> Bool {
        let p = seen.split(separator: "|", maxSplits: 1).map(String.init)
        return p.count == 2 && p[0] == AppModel.today && p[1].split(separator: ",").contains { $0 == id }
    }
    private func markSeen(_ id: String) {
        guard !isSeen(id) else { return }
        let p = seen.split(separator: "|", maxSplits: 1).map(String.init)
        seen = p.count == 2 && p[0] == AppModel.today ? seen + "," + id : "\(AppModel.today)|\(id)"
    }

    private var notes: [Note] {
        let code = Persona.code, d0 = UserDefaults.standard
        var a: [Note] = []
        if code == "INFP", Calendar.current.component(.weekday, from: Date()) == 1 || LaunchArgs.has("-fpLetter") {
            a.append(Note(id: "letter", icon: "envelope.open.fill", title: "饭票的信", perk: .letter))
        }
        let sent = d0.double(forKey: "fp.letterDate")
        if sent > 0, Date().timeIntervalSince1970 - sent > 30 * 86400 || LaunchArgs.has("-fpLetterBack") {
            a.append(Note(id: "back", icon: "envelope.badge.fill", title: "一个月前的信", perk: .futureLetter))
        }
        if code == "ISFJ", model.hour >= 21 || LaunchArgs.has("-fpGoodnight") {
            a.append(Note(id: "gn", icon: "moon.zzz.fill", title: "晚安卡", perk: .goodnight))
        }
        if Perk.idea.on { a.append(Note(id: "idea", icon: "lightbulb.fill", title: "今日灵感", perk: .idea)) }
        if Perk.surprise.on {
            let t = Fun.surprises[Fun.dayIndex(Fun.surprises.count)]
            a.append(Note(id: "surprise", icon: "sparkles", title: "今日惊喜", act: { model.say(t) }))
        }
        if PerkStore.happyToday { a.append(Note(id: "happy", icon: "party.popper.fill", title: "今天随便吃", perk: .happy, dot: false)) }
        if !restart.isEmpty { a.append(Note(id: "restart", icon: "arrow.counterclockwise.circle.fill", title: "重新开始第 \(PerkStore.daysSince(restart)) 天", perk: .restart, dot: false)) }
        if code == "INFJ" || d0.object(forKey: "fp.intent.\(PerkStore.week)") != nil, !PerkStore.intent.isEmpty {
            a.append(Note(id: "intent", icon: "heart.text.square.fill", title: "这周的意图", perk: .intent))
        }
        if !PerkStore.rules.isEmpty { a.append(Note(id: "rules", icon: "list.bullet.clipboard.fill", title: "我的规则", perk: .rules)) }
        if code == "ENTJ", Lever.best(h) != nil { a.append(Note(id: "lever", icon: "arrow.up.forward.circle.fill", title: "最大提升点", perk: .lever)) }
        if Perk.countdown.on, d0.double(forKey: "fp.goalDate") > 0 {
            let days = max(0, Int(ceil((d0.double(forKey: "fp.goalDate") - Date().timeIntervalSince1970) / 86400)))
            a.append(Note(id: "count", icon: "flag.checkered", title: "目标还有 \(days) 天", perk: .countdown, dot: false))
        }
        if Perk.hpBar.on {
            a.append(Note(id: "hp", icon: "bolt.heart.fill", title: "蛋白 HP \(Fmt.n(h.eaten.p))/\(Fmt.n(h.T.protein))", perk: .proteinRush, dot: false))
        }
        if Perk.combo.on, combo >= 2 { let n = combo; a.append(Note(id: "combo", icon: "flame.fill", title: "\(n) 连击", dot: false, act: { model.say("今天连着吃完了 \(n) 顿") })) }
        // 没看过的排前面
        return a.filter { $0.dot && !isSeen($0.id) } + a.filter { !($0.dot && !isSeen($0.id)) }
    }

    private func notePill(_ n: Note) -> some View {
        let new = n.dot && !isSeen(n.id)
        return Button {
            markSeen(n.id)
            if let f = n.act { f() } else if let p = n.perk { bus.zoomPerk = p; bus.open = p }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: n.icon).font(.system(size: 13, weight: .bold)).foregroundStyle(new ? Warm.amber : Warm.ink2)
                Text(n.title).font(.system(size: 13, weight: .heavy)).foregroundStyle(Warm.ink).monospacedDigit()
            }
            .padding(.horizontal, 14).frame(height: 44)
            .glassCard(cornerRadius: 22, interactive: true)
            .overlay(alignment: .topTrailing) {
                if new { Circle().fill(Warm.amber).frame(width: 9, height: 9).shadow(color: Warm.amber.opacity(0.8), radius: 4).padding(.top, 1).padding(.trailing, 5) }
            }
        }
        .buttonStyle(.press(0.95))
        .zoomSource(id: "perk-\(n.perk?.rawValue ?? n.id)", radius: 22)
        .accessibilityLabel(new ? "\(n.title)，有新的" : n.title)
    }

    private func rotatePill(_ r: HomeRotate) -> some View {
        Menu {
            Button("一直用这种", action: r.keep)
            Button("换一种", action: r.next)
        } label: {
            Label("今天：\(r.name)", systemImage: "shuffle").font(.system(size: 13, weight: .heavy)).foregroundStyle(Warm.ink)
                .padding(.horizontal, 14).frame(height: 44).glassCard(cornerRadius: 22, interactive: true)
        }
    }

    private func chip(_ p: Perk) -> some View {
        Button { bus.zoomPerk = p; bus.open = p } label: {
            HStack(spacing: 7) {
                Image(systemName: p.icon).font(.system(size: 13, weight: .bold)).foregroundStyle(warm ? Warm.ink2 : hx(p.color))
                Text(p.name).font(.system(size: 13, weight: .heavy)).foregroundStyle(warm ? Warm.ink : .white)
            }
            .padding(.horizontal, 14).frame(height: 44)
            .glassCard(cornerRadius: 22, tint: warm ? nil : hx(p.color).opacity(0.1), interactive: true)
        }
        .buttonStyle(.press(0.95))
        // 6.6 页面从这张小卡片里放大出来
        .zoomSource(id: "perk-\(p.rawValue)", radius: 22)
    }

    @ViewBuilder private var banners: some View {
        let code = Persona.code
        if PerkStore.happyToday {
            line("party.popper.fill", hx(0xff8a90), "今天开心随便吃", "不算超、不提醒，明天照常", action: ("不了", { happy = "" }))
                .shimmer()
        }
        if !restart.isEmpty {
            let n = PerkStore.daysSince(restart)
            line("arrow.counterclockwise.circle.fill", hx(0x7fd6c2), "重新开始第 \(n) 天", n == 1 ? "从今天算第一天，以前的不算失败" : "一天一天来，已经 \(n) 天了")
        }
        if code == "INFJ" || UserDefaults.standard.object(forKey: "fp.intent.\(PerkStore.week)") != nil, !PerkStore.intent.isEmpty {
            line("heart.text.square.fill", hx(0x9a8cff), "这周：\(PerkStore.intent)", nil, action: ("改", { bus.open = .intent }))
        }
        if let r = PerkStore.rules.first ?? (code == "ISTJ" && LaunchArgs.has("-fpMBTI") ? "晚上不喝奶茶" : nil) {
            line("list.bullet.clipboard.fill", hx(0xffd27a), "我的规则：\(r)", nil, action: ("看", { bus.open = .rules }))
        }
        if Perk.combo.on {
            let n = combo
            if n >= 2 { HStack { ComboBadge(n: n); Spacer() }.animation(.spring(response: 0.4, dampingFraction: 0.55), value: n) }
        }
        if code == "ISFJ", model.hour >= 21 || LaunchArgs.has("-fpGoodnight") {
            GoodnightCard()
        }
        if code == "INFP", Calendar.current.component(.weekday, from: Date()) == 1 || LaunchArgs.has("-fpLetter") {
            line("envelope.open.fill", hx(0x7fd6c2), "饭票给你写了一封信", "这周的你，它都看到了", action: ("拆开", { bus.open = .letter }))
                .shimmer()
        }
        if code == "ENTJ", let l = Lever.best(h) {
            line("arrow.up.forward.circle.fill", hx(0x9a8cff), l.0, l.1)
        }
    }

    /// 今天从第一顿开始连着吃完的顿数
    private var combo: Int {
        var n = 0
        for m in d.meals { if m.done { n += 1 } else { break } }
        return n
    }

    private func line(_ icon: String, _ c0: Color, _ title: String, _ sub: String?, action: (String, () -> Void)? = nil) -> some View {
        // 6.29 暖色首页：信、规则这些横条不再各用各的冷色（青、紫），统一琥珀
        let c = warm ? Warm.amber : c0
        return HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 15, weight: .bold)).foregroundStyle(c)
                .frame(width: 32, height: 32).background(c.opacity(warm ? 0.12 : 0.15), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 14, weight: .heavy)).foregroundStyle(warm ? Warm.ink : .white).lineLimit(1)
                if let sub { Text(sub).font(.system(size: 11.5)).foregroundStyle(warm ? Warm.ink2 : PS.ink2).lineLimit(1) }
            }
            Spacer(minLength: 0)
            if let a = action {
                Button(a.0, action: a.1).font(.system(size: 12.5, weight: .heavy)).foregroundStyle(.white)
                    .padding(.horizontal, 11).frame(height: 28).glassCapsule()
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .glassCard(cornerRadius: 18, tint: warm ? nil : c.opacity(0.08))
        .transition(.depthDrop)
    }
}

/// ENTJ：最大提升点（只按今天的缺口算，便宜、宿舍能拿到的）
enum Lever {
    static func best(_ h: HomeVM) -> (String, String)? {
        let left = h.T.protein - h.eaten.p
        if left > 6 {
            let eggs = Int((left / 6.5).rounded(.up))
            if left <= 20 { return ("最大提升点：加 \(eggs) 个蛋", "今天还差 \(Fmt.n(left))g，鸡蛋每个约 6.5g、¥0.8") }
            let milk = Int((left / 8).rounded(.up))
            return ("最大提升点：牛奶 \(min(milk, 3)) 盒 + 蛋", "还差 \(Fmt.n(left))g；长期看：每天早餐多 1 个蛋 = 每周 +45g")
        }
        return ("今天已经达标", "长期看：每天早餐多 1 个蛋 = 每周 +45g 蛋白")
    }
}

/// ISFJ 晚安卡
struct GoodnightCard: View {
    @State private var text = UserDefaults.standard.string(forKey: "fp.gn.\(PerkStore.today)") ?? ""
    @State private var saved = false
    @FocusState private var focus: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                OrbView(size: 33).frame(width: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text("今天辛苦了").font(.system(size: 17, weight: .heavy)).foregroundStyle(.white)
                    Text("照顾别人的时候，也照顾了自己吗？").font(.system(size: 12.5)).foregroundStyle(PS.ink2)
                }
            }
            HStack {
                TextField("今天我照顾好了自己：", text: $text).focused($focus)
                    .font(.system(size: 14)).foregroundStyle(.white)
                    .padding(.horizontal, 12).frame(height: 40).background(.white.opacity(0.07), in: Capsule())
                Button(saved ? "记好了" : "记下") {
                    UserDefaults.standard.set(text, forKey: "fp.gn.\(PerkStore.today)")
                    focus = false
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { saved = true }
                }
                .font(.system(size: 13, weight: .heavy)).foregroundStyle(PS.onRed)
                .padding(.horizontal, 14).frame(height: 40).background(saved ? hx(0x58b26a) : PS.red, in: Capsule())
                .contentTransition(.opacity)
            }
        }
        .padding(14)
        .glassCard(cornerRadius: 22, tint: hx(0x7a5cff).opacity(0.14))
        .sensoryFeedback(.success, trigger: saved)
    }
}

/// 全部专属功能：16 型都能用
struct AllPerks: View {
    @Environment(AppModel.self) private var model
    let h: HomeVM
    let d: DayPlan

    var body: some View {
        SheetFrame(title: "专属功能", bg: "bg_perks") {
            EmblemHeader(kind: .perks, height: 150)
            // 6.19 学 Norg 的计划库：16 种人格的大图卡横着滑，点进去整页大图开头（PerksGallery.swift）
            PerksGallery(h: h, d: d)
        }
    }
}

/// 每个专属功能打开的那一页
struct PerkSheet: View {
    @Environment(AppModel.self) private var model
    let perk: Perk
    let h: HomeVM
    let d: DayPlan

    var body: some View {
        SheetFrame(title: perk.name) {
            // 6.0 每个功能页顶上一个金黄立体标志（字是功能名的第一个字）
            EmblemHeader(kind: .perks, glyph: perk.glyph, height: 150)
            Text(perk.sub).font(.system(size: 14)).foregroundStyle(PS.ink2)
            switch perk {
            case .rules: RulesView()
            case .goodnight: GoodnightCard()
            case .tasks: TasksView(h: h, d: d)
            case .aa: AAView()
            case .happy: HappyView()
            case .compare: CompareView()
            case .intent: IntentView()
            case .lever: LeverView(h: h)
            case .cheer: CheerView()
            case .focus: FocusView()
            case .letter: LetterView(h: h, d: d)
            case .restart: RestartView()
            case .fixedTier: FixedTierView()
            case .safeCard: MessageCardView(presets: ["我这周吃得很好，别担心", "今天按时吃了三顿饭", "食堂的饭还挺好吃的", "我会照顾好自己的"], title: "报平安")
            case .cheerCard: MessageCardView(presets: ["一起加油，下周一起吃够 5 天", "你这周已经很棒了", "明天一起去食堂吧"], title: "给你的一句话")
            case .board: BoardView(h: h)
            case .shareMenu: ShareMenuView(h: h)
            case .toolbox: ToolboxView()
            case .whatIf: WhatIfView()
            case .futureLetter: FutureLetterView()
            case .countdown: CountdownView()
            case .talkCards: TalkCardsView()
            case .idea: IdeaView()
            case .backupRemind: BackupRemindView()
            case .calmList: CalmListView()
            case .gauges: ThreeGaugesView(h: h)
            case .roommates: RoommateNotesView()
            case .suppCalc: SuppCalcView(h: h)
            case .dailySign: DailySignView()
            case .week3s: ThreeSecondWeekView(h: h)
            case .lot: LotView()
            case .goalTree: GoalTreeView(h: h)
            case .mindful: MindfulMinuteView()
            case .battlePlan: BattlePlanView()
            case .invite: InviteCardView()
            case .foodCompare: FoodCompareView()
            case .dreams: DreamMenuView()
            case .guessPrice: GuessPriceView()
            case .tinySteps: TinyStepsView()
            case .windows: FavWindowsView()
            case .selfCare: SelfCareView()
            case .dailyTasks: DailyTasksView(h: h)
            case .birthdays: BirthdaysView()
            case .cooker: CookerView()
            case .swipeDish: SwipeDishView()
            case .pick30: Pick30View()
            case .teaCal: TeaCalendarView()
            case .stockOpt: StockOptView()
            case .weekQ: WeekQuestionView()
            case .milestones: MilestonesView(h: h)
            case .thanks: ThanksCardView()
            case .experiment: ExperimentView()
            case .moodCal: MoodCalendarView()
            case .rareProtein: RareProteinView()
            case .tried: TriedLogView()
            case .statement: StatementView(h: h)
            case .gentleWeek: GentleWeekView(h: h)
            case .yearGoal: YearGoalView()
            case .tableEst: TableEstimateView()
            case .rawTable: RawTableView()
            case .shops: ShopsView()
            case .proteinRush: ProteinRushView(h: h)
            case .catDance: GuessKcalView()
            case .hug: NoteSelfView()
            case .costTrend: CostTrendView()
            case .values: ValuesView()
            case .rank: RankView()
            case .carry: CarryListView()
            case .whyNumber: WhyNumberView(h: h)
            case .joyJar: JoyJarView()
            case .challenge: ChallengeSlotView()
            case .adventure: AdventureMapView()
            default: if perk.isToggle { PerkToggleView(perk: perk) } else { Perk6View(perk: perk, h: h) }
            }
        }
    }
}

struct RulesView: View {
    @State private var rules = PerkStore.rules
    @State private var new = ""
    var body: some View {
        VStack(spacing: 8) {
            ForEach(Array(rules.enumerated()), id: \.offset) { i, r in
                HStack {
                    Text("\(i + 1).").font(.system(size: 14, weight: .heavy, design: .monospaced)).foregroundStyle(hx(0xffd27a))
                    Text(r).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                    Spacer()
                    Button { withAnimation { rules.remove(at: i); PerkStore.rules = rules } } label: { Image(systemName: "minus.circle.fill").foregroundStyle(PS.ink3) }
                }
                .padding(12).glassCard(cornerRadius: 16)
                .transition(.move(edge: .leading).combined(with: .opacity))
            }
            HStack {
                TextField("比如：晚上不喝奶茶", text: $new).padding(.horizontal, 12).frame(height: 42).background(.white.opacity(0.07), in: Capsule())
                Button("加上") {
                    guard !new.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { rules.append(new); PerkStore.rules = rules; new = "" }
                }
                .font(.system(size: 14, weight: .heavy)).foregroundStyle(PS.onRed).padding(.horizontal, 16).frame(height: 42).background(PS.red, in: Capsule())
            }
            if rules.isEmpty {
                Text("常见的：晚上不喝奶茶 · 一周外卖不超过 3 次 · 早饭一定吃 · 每天两盒奶").font(.system(size: 12)).foregroundStyle(PS.ink3)
            }
        }
    }
}

struct TasksView: View {
    let h: HomeVM
    let d: DayPlan
    var body: some View {
        let items: [(String, Bool)] = d.meals.map { ("\($0.name)记了", $0.done) }
            + [("蛋白吃够 \(Fmt.n(h.T.protein))g", h.eaten.p >= h.T.protein - 2),
               ("水喝够 \(Fmt.n(h.x?.water.goal ?? 1700)) 毫升", (h.x?.water.ml ?? 0) >= (h.x?.water.goal ?? 1700)),
               ("不超今天的饭钱", h.eaten.cost <= h.budget + 0.01)]
        let done = items.filter(\.1).count
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("完成 \(done)/\(items.count)").font(.system(size: 26, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                Spacer()
                ProgressView(value: Double(done), total: Double(items.count)).tint(hx(0xffd27a)).frame(width: 120)
            }
            ForEach(items, id: \.0) { it in
                HStack(spacing: 10) {
                    Image(systemName: it.1 ? "checkmark.square.fill" : "square").font(.system(size: 20)).foregroundStyle(it.1 ? hx(0xa9d38f) : PS.ink3)
                        .symbolEffect(.bounce, value: it.1)
                    Text(it.0).font(.system(size: 15, weight: .semibold)).foregroundStyle(it.1 ? PS.ink2 : .white).strikethrough(it.1)
                    Spacer()
                }
                .padding(.vertical, 6)
            }
            Text("自动勾：记了、吃够了就打勾，不用手点。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
        .padding(16).glassCard(cornerRadius: 22)
    }
}

struct AAView: View {
    @State private var total = 180.0
    @State private var people = 4
    var body: some View {
        let each = total / Double(max(1, people))
        VStack(spacing: 14) {
            HStack {
                Text("一共").foregroundStyle(PS.ink2)
                TextField("总价", value: $total, format: .number).keyboardType(.decimalPad)
                    .font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                Text("元").foregroundStyle(PS.ink2)
            }
            .padding(14).glassCard(cornerRadius: 18)
            Stepper("\(people) 个人", value: $people, in: 1...30).font(.system(size: 16, weight: .bold))
            Text("每人 ¥\(String(format: "%.2f", each))")
                .font(.system(size: 34, weight: .black, design: .rounded)).foregroundStyle(hx(0xffd27a))
                .contentTransition(.numericText()).animation(.spring, value: each)
            ShareLink(item: "今天这顿一共 ¥\(String(format: "%.2f", total))，\(people) 个人，每人 ¥\(String(format: "%.2f", each))～（饭票算的）") {
                Label("发到群里", systemImage: "square.and.arrow.up").font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed)
                    .frame(maxWidth: .infinity).frame(height: 50).background(PS.red, in: Capsule())
            }
        }
    }
}

struct HappyView: View {
    @AppStorage("fp.happyDay") private var happy = ""
    @State private var boom = 0
    var body: some View {
        let on = happy == PerkStore.today
        VStack(spacing: 16) {
            ZStack {
                Image(systemName: "party.popper.fill").font(.system(size: 80)).foregroundStyle(LinearGradient(colors: [hx(0xffd27a), hx(0xff8a90)], startPoint: .top, endPoint: .bottom))
                    .symbolEffect(.bounce, value: boom)
                Burst(trigger: boom, origin: .init(x: 0.5, y: 0.5), count: 60)
            }
            .frame(height: 160)
            Text(on ? "今天是开心日！" : "今天想放开吃一天？").font(.system(size: 22, weight: .heavy)).foregroundStyle(.white)
            Text("这一天不算超、不推送、首页不出红字。明天自动回到平常。一个月别超过几次就好～").font(.system(size: 13)).foregroundStyle(PS.ink2).multilineTextAlignment(.center)
            Button(on ? "不开心日了" : "今天开心随便吃") {
                happy = on ? "" : PerkStore.today
                if !on { boom += 1 }
                if let h = AppModelRef.home { PushPlan.reset(); PushPlan.sync(h) }
            }
            .font(.system(size: 17, weight: .heavy)).foregroundStyle(PS.onRed)
            .frame(maxWidth: .infinity).frame(height: 52).background(on ? Color.white.opacity(0.1) : PS.red, in: Capsule())
            .buttonStyle(.press(0.95))
        }
        .sensoryFeedback(.success, trigger: boom)
    }
}

/// 给不在 View 里的地方拿到首页数据
@MainActor enum AppModelRef { static weak var model: AppModel?; static var home: HomeVM? { model?.home } }

struct CompareView: View {
    @Environment(AppModel.self) private var model
    @State private var t: TiersVM?
    @State private var loaded = false
    var body: some View {
        Group { inner }
            .task { t = await model.tiers(); withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { loaded = true } }
    }
    @ViewBuilder private var inner: some View {
        if let t, !t.tiers.isEmpty {
            let maxP = t.tiers.map(\.p).max() ?? 1, maxC = t.tiers.map(\.cash).max() ?? 1, maxK = t.tiers.map(\.kcal).max() ?? 1
            let best = t.tiers.max { a, b in a.p / max(1, a.cash) < b.p / max(1, b.cash) }
            VStack(spacing: 12) {
                ForEach(t.tiers) { x in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(x.n).font(.system(size: 17, weight: .heavy)).foregroundStyle(.white)
                            if x.key == best?.key { Text("每元蛋白最高").font(.system(size: 11, weight: .heavy)).foregroundStyle(.black).padding(.horizontal, 7).padding(.vertical, 2).background(hx(0xffd27a), in: Capsule()) }
                            Spacer()
                            Text("¥\(Fmt.n(x.cash))").font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                        }
                        bar("蛋白", loaded ? x.p / maxP : 0, "\(Fmt.n(x.p))g", hx(0xa9d38f))
                        bar("热量", loaded ? x.kcal / maxK : 0, "\(Fmt.n(x.kcal)) 千卡", hx(0xff8a90))
                        bar("花费", loaded ? x.cash / maxC : 0, "¥\(Fmt.n(x.cash))", hx(0xffd27a))
                        Text("每块钱 \(String(format: "%.1f", x.p / max(1, x.cash)))g 蛋白 · 用到柜子 \(Fmt.n(x.stockN)) 样").font(.system(size: 12)).foregroundStyle(PS.ink3)
                    }
                    .padding(14).glassCard(cornerRadius: 20, tint: x.key == best?.key ? hx(0xffd27a).opacity(0.1) : nil)
                }
            }
        } else {
            if loaded { Text("现在算不出三档（还没设饭钱或计划）。").font(.system(size: 14)).foregroundStyle(PS.ink2) } else { ProgressView().tint(.white) }
        }
    }
    private func bar(_ n: String, _ v: Double, _ s: String, _ c: Color) -> some View {
        HStack(spacing: 8) {
            Text(n).font(.system(size: 12, weight: .bold)).foregroundStyle(PS.ink2).frame(width: 30, alignment: .leading)
            GeometryReader { g in
                Capsule().fill(.white.opacity(0.07)).overlay(alignment: .leading) { Capsule().fill(c).frame(width: g.size.width * v) }
            }
            .frame(height: 8)
            Text(s).font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(.white).frame(width: 74, alignment: .trailing)
        }
    }
}

struct IntentView: View {
    @State private var text = PerkStore.intent
    @Environment(\.dismiss) private var dismiss
    let picks = ["这周不熬夜吃夜宵", "每天都吃早饭", "少点两次外卖", "每天两盒奶", "对自己温柔一点"]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("这周我想……", text: $text, axis: .vertical).font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                .padding(14).glassCard(cornerRadius: 18)
            PerkChips(items: picks) { text = $0 }
            Button("就这个") { PerkStore.intent = text; dismiss() }
                .font(.system(size: 16, weight: .heavy)).foregroundStyle(PS.onRed).frame(maxWidth: .infinity).frame(height: 50).background(PS.red, in: Capsule())
            Text("一周只写一句。周日晚上饭票会问你：这周做到了吗？做到一半也算。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
    }
}

struct PerkChips: View {
    let items: [String]
    let tap: (String) -> Void
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.self) { s in
                    Button(s) { tap(s) }.font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                        .padding(.horizontal, 12).frame(height: 34).glassCapsule()
                }
            }
            .padding(.horizontal, 16)
        }
        // 6.3.4 一排按钮一直排到屏幕边（以前在内容边上被一刀切掉）
        .padding(.horizontal, -16)
    }
}

struct LeverView: View {
    let h: HomeVM
    var body: some View {
        let l = Lever.best(h)
        VStack(alignment: .leading, spacing: 12) {
            Text(l?.0 ?? "").font(.system(size: 24, weight: .heavy)).foregroundStyle(.white)
            Text(l?.1 ?? "").font(.system(size: 14)).foregroundStyle(PS.ink2)
            VStack(alignment: .leading, spacing: 8) {
                Text("一周能多出多少").font(.system(size: 13, weight: .heavy)).foregroundStyle(PS.ink2)
                lever("早餐多 1 个蛋", 45, "¥5.6")
                lever("每天加 1 盒奶", 56, "¥17")
                lever("午饭荤菜多半份", 70, "¥21")
                lever("奶茶换无糖豆浆", 21, "省 ¥40")
            }
            .padding(14).glassCard(cornerRadius: 20)
        }
    }
    private func lever(_ n: String, _ g: Double, _ c: String) -> some View {
        HStack {
            Text(n).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
            Spacer()
            Text("+\(Int(g))g").font(.system(size: 14, weight: .heavy, design: .rounded)).foregroundStyle(hx(0xa9d38f))
            Text(c).font(.system(size: 12)).foregroundStyle(PS.ink3).frame(width: 56, alignment: .trailing)
        }
    }
}

struct CheerView: View {
    let lines = ["今天吃饭了吗？一起去二食堂～", "你这周已经很棒了，慢慢来", "不用每天都完美，吃了就好", "明天早饭我给你带个蛋？", "一起加油，下周一起吃够 5 天"]
    var body: some View {
        VStack(spacing: 8) {
            ForEach(lines, id: \.self) { s in
                ShareLink(item: s) {
                    HStack {
                        Text(s).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "paperplane.fill").foregroundStyle(hx(0x9a8cff))
                    }
                    .padding(14).glassCard(cornerRadius: 18, interactive: true)
                }
            }
            Text("都是不会给人压力的话：不提体重，不比谁吃得少。").font(.system(size: 12)).foregroundStyle(PS.ink3)
        }
    }
}

struct FocusView: View {
    @State private var end: Date? = UserDefaults.standard.object(forKey: "fp.focusEnd") as? Date
    @State private var total: Double = UserDefaults.standard.double(forKey: "fp.focusTotal")
    var body: some View {
        VStack(spacing: 16) {
            if let end, end > Date() {
                TimelineView(.periodic(from: .now, by: 1)) { tl in
                    let left = max(0, end.timeIntervalSince(tl.date))
                    ZStack {
                        Circle().stroke(.white.opacity(0.08), lineWidth: 12)
                        Circle().trim(from: 0, to: left / max(1, total))
                            .stroke(AngularGradient(colors: [hx(0x7fd6c2), hx(0x9a8cff), hx(0x7fd6c2)], center: .center), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                            .rotationEffect(.degrees(-90)).animation(.linear(duration: 1), value: left)
                        VStack(spacing: 2) {
                            Text(String(format: "%d:%02d", Int(left) / 60, Int(left) % 60)).font(.system(size: 38, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                                .contentTransition(.numericText(countsDown: true))
                            Text("到点叫你吃饭").font(.system(size: 12, weight: .bold)).foregroundStyle(PS.ink2)
                        }
                    }
                    .frame(width: 200, height: 200)
                }
                Button("提前结束") { stop() }.font(.system(size: 15, weight: .heavy)).foregroundStyle(.white).padding(.horizontal, 20).frame(height: 44).glassCapsule()
            } else {
                Text("专心做事的时候最容易忘了吃饭。开一个，到点轻轻叫你一声。").font(.system(size: 14)).foregroundStyle(PS.ink2)
                HStack(spacing: 8) {
                    ForEach([25, 50, 90], id: \.self) { m in
                        Button("\(m) 分钟") { start(m) }.font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).frame(height: 48).background(m == 50 ? PS.red : Color.white.opacity(0.08), in: Capsule())
                    }
                }
                .buttonStyle(.press(0.95))
            }
        }
        .frame(maxWidth: .infinity)
        .task { if LaunchArgs.has("-fpFocus"), end == nil { start(50) } }
    }
    private func start(_ m: Int) {
        let e = Date().addingTimeInterval(Double(m * 60))
        total = Double(m * 60)
        UserDefaults.standard.set(e, forKey: "fp.focusEnd"); UserDefaults.standard.set(total, forKey: "fp.focusTotal")
        let n = UNMutableNotificationContent()
        n.title = "专注 \(m) 分钟到了"
        n.body = "大脑也要吃饭。打开看看这一顿吃什么。"
        n.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "fp.focus", content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: Double(m * 60), repeats: false)))
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { end = e }
    }
    private func stop() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["fp.focus"])
        UserDefaults.standard.removeObject(forKey: "fp.focusEnd")
        withAnimation { end = nil }
    }
}

struct LetterView: View {
    let h: HomeVM
    let d: DayPlan
    @State private var open = false
    var body: some View {
        let days = Int(h.week ?? 0)
        VStack(spacing: 14) {
            ZStack {
                // 信封打开：信纸从里面抽出来
                // 6.10.1 钛与光：信纸是玻璃卡 + 白字（以前是一整块亮色，把黑夜打断了）
                RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Look.ti ? Color.clear : hx(0xf3e3c3))
                    .frame(height: open ? 360 : 120)
                    .modifier(LetterGlass())
                    .overlay(alignment: .topLeading) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("亲爱的你：").font(.system(size: 17, weight: .heavy))
                            Text("这周你有 \(days) 天好好吃了饭\(days >= 4 ? "，比你想的要厉害" : "。没做到每天也没关系，你一直在回来")。")
                            Text("我看到你在忙的时候也记得吃一口，在不开心的时候也没有放弃自己。")
                            Text("下周不用更努力，照现在这样就很好。想吃什么，我们一起慢慢排。")
                            Spacer()
                            HStack { Spacer(); Text("—— 饭票").font(.system(size: 14, weight: .heavy)) }
                        }
                        .font(.system(size: 15)).foregroundStyle(Look.ti ? Color.white : hx(0x3a2a20)).padding(18)
                        .opacity(open ? 1 : 0)
                    }
                    .overlay {
                        if !open {
                            VStack(spacing: 6) {
                                Image(systemName: "envelope.fill").font(.system(size: 44)).foregroundStyle(Look.ti ? Color.white.opacity(0.9) : PS.red)
                                Text("点一下拆开").font(.system(size: 13, weight: .bold)).foregroundStyle(Look.ti ? Color.white.opacity(0.6) : hx(0x7a5a40))
                            }
                        }
                    }
                    .onTapGesture { withAnimation(.spring(response: 0.7, dampingFraction: 0.75)) { open = true } }
                OrbView(size: 50).frame(width: 72)
                    .offset(x: -120, y: open ? 150 : 50).opacity(open ? 1 : 0)
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: open)
        .task { if LaunchArgs.has("-fpLetter") { try? await Task.sleep(for: .milliseconds(1200)); withAnimation(.spring(response: 0.7, dampingFraction: 0.75)) { open = true } } }
    }
}

struct RestartView: View {
    @AppStorage("fp.restart") private var restart = ""
    @State private var boom = 0
    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Image(systemName: "sunrise.fill").font(.system(size: 76)).foregroundStyle(LinearGradient(colors: [hx(0xffd27a), hx(0xff8a90)], startPoint: .top, endPoint: .bottom))
                    .symbolEffect(.bounce, value: boom)
                Fireworks(trigger: boom)
            }
            .frame(height: 170)
            Text(restart.isEmpty ? "随时可以重新开始" : "重新开始第 \(PerkStore.daysSince(restart)) 天").font(.system(size: 22, weight: .heavy)).foregroundStyle(.white)
            Text("以前断掉的不算失败，记录也都还在。点一下，从今天算第一天。").font(.system(size: 13)).foregroundStyle(PS.ink2).multilineTextAlignment(.center)
            Button(restart.isEmpty ? "从今天重新开始" : "再重新开始一次") { restart = PerkStore.today; boom += 1 }
                .font(.system(size: 17, weight: .heavy)).foregroundStyle(PS.onRed).frame(maxWidth: .infinity).frame(height: 52).background(PS.red, in: Capsule())
                .buttonStyle(.press(0.95))
        }
        .sensoryFeedback(.success, trigger: boom)
    }
}

/// ISTP 极简首页：一个数字、一个按钮
struct HSMinimal: View {
    let D: HSData
    let act: HSAct
    var body: some View {
        let left = max(0, D.h.T.protein - D.h.eaten.p)
        VStack(spacing: 18) {
            Spacer(minLength: 30)
            Text(left > 0 ? "\(Fmt.n(left))" : "0").font(.system(size: 120, weight: .black, design: .rounded)).foregroundStyle(.white)
                .contentTransition(.numericText(countsDown: true)).animation(.spring(response: 0.6, dampingFraction: 0.8), value: left)
            Text(left > 0 ? "g 蛋白还差" : "今天够了").font(.system(size: 17, weight: .bold)).foregroundStyle(PS.ink2)
            if let f = D.f {
                VStack(spacing: 6) {
                    Text("\(f.name) · \(f.left.prefix(3).map(\.n).joined(separator: "、"))").font(.system(size: 14, weight: .semibold)).foregroundStyle(PS.ink2).lineLimit(1)
                    HSEatButton(on: D.eating == f.id, title: "吃了", height: 64, size: 22) { act.eat(f.id) }
                        .frame(maxWidth: 260)
                }
            }
            Spacer(minLength: 30)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .glassCard(cornerRadius: 32)
    }
}

/// ISFP 季节主题：页面后面一团当季的颜色
struct SeasonGlow: View {
    var body: some View {
        let m = Calendar.current.component(.month, from: Date())
        let c: [Color] = switch m {
        case 3...5: [hx(0xffa8c8), hx(0xa9e8a0)]     // 春：樱花、嫩绿
        case 6...8: [hx(0x7fd6ff), hx(0xfff07a)]     // 夏：海、柠檬
        case 9...11: [hx(0xffb06a), hx(0xd86a4a)]    // 秋：橘、枫
        default: [hx(0xb8d8ff), hx(0xffffff)]        // 冬：雪
        }
        TimelineView(.animation(minimumInterval: 1 / 20)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            ZStack {
                Circle().fill(c[0].opacity(0.22)).frame(width: 320).blur(radius: 70).offset(x: -90 + 30 * sin(t / 5), y: -40 + 20 * cos(t / 6))
                Circle().fill(c[1].opacity(0.16)).frame(width: 260).blur(radius: 70).offset(x: 120 + 25 * cos(t / 7), y: 60 + 25 * sin(t / 4))
            }
        }
        .allowsHitTesting(false)
    }
}

/// 6.10.1 饭票的信：钛与光里信纸是玻璃卡
private struct LetterGlass: ViewModifier {
    func body(content: Content) -> some View {
        if Look.ti { content.glassCard(cornerRadius: 18) } else { content }
    }
}
