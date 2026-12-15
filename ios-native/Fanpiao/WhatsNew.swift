import SwiftUI

// 5.0 起：每次更新后第一次打开，弹一次「这次更新了什么」。

enum WhatsNew {
    static let items: [(String, String, String, UInt32)] = [
        ("sparkles", "专属功能 · 第八批", "每型再加一个：菜品备注、省钱小办法、周日 5 分钟复盘、饭搭子排班、自制菜计算、好看的低糖甜品、我饿了、主题周、偏离警报、精力和吃饭、1 分钟早会、一周不剩饭、最少决定的一周、菜的小故事、新组合实验室、这周的故事。在「专属功能」里 16 型的都能用。", 0xe8e8ed),
        ("sparkles", "专属功能 · 第七批", "每型再加一个：吃过次数、当季便宜菜、外卖占比、宿舍购物清单、网购价格记录、心情配色、今日最佳一顿、快乐指数、决策日志、感恩一餐、没吃够复盘、推荐给朋友的菜单、每周冷知识、情绪进食理解卡、新鲜度提醒、心情光带。在「专属功能」里 16 型的都能用。", 0xe8e8ed),
        ("yensign.circle", "钱说得更清楚", "早上三档写明「蛋白都够」；花多了的那天只亮一颗橙色小点；「月底钱紧」改成「钱有点紧」（每天能花的不到原来 7 成时）；超出的那天会说「要吃够蛋白最少也得这么多」。", 0x0a84ff),
        ("moon.stars", "女生模式：这几天", "首页多了一条「第 x 天 · 经前一周」，点开能看：体重只和上个周期的同一天比（经前涨的多半是水）、经前想吃甜的咸的时更抗饿的替代零食、今天的钙和铁、该找医生看看的提醒。经期数据只在这台手机上。", 0xe8e8ed),
        ("wind", "嘴馋暂停", "想吃零食时点一下，跟着一颗光呼吸 3 分钟，再决定吃不吃。想吃就吃一小份，不怪自己。", 0xe8e8ed),
        ("play.rectangle", "6 个 30 秒小科普", "体重涨的半斤多半是水、经前更容易饿不是你的错、经前爆痘别怪那顿饭、补铁配个橙子、不喝奶钙从哪来、饿着肚子晚上更容易暴食。还有这个月的回顾卡，只写好好吃饭的天数，不写体重。长按一样吃的，能记「只吃了 1/3 份」。", 0xe8e8ed),
        ("circle.circle", "新的打开动画", "打开饭票时，黑屏里先亮起一点光，长成钛金属光球，钛环转着落到位，「fanpiao」细字淡进来、一道光扫过。别的页面顶上换成了钛金属徽章，正面一个发光的图标。", 0xdfe8ff),
        ("sparkle", "光更像光了", "玻璃卡片边上的亮线现在沿着一圈慢慢变亮变暗，上沿是一团没有硬边的柔光，手机一歪会绕着转；背景的光雾往反方向挪得更明显。整页不再跟着手机转，卡片静止时是平的。滑出屏幕顶上的卡片会往后倒、变暗。心情换成一排光点，日历、咖啡因、「+」按钮都换成了钛和玻璃，打卡不再显示「连续几天」。", 0xd9dade),
        ("sparkles", "专属功能 · 第六批", "每型再加一个，这批多半和钱有关：月度对账、吃多了也没关系、超支提前预警、拼单团长、任意商品比价、今日一味、极限省钱挑战、省下的钱换奶茶、约束下最便宜、每月一个小改变、预算优化建议、温柔的提醒措辞、数据沙盒、最小方案、头脑风暴菜单、惊喜成就。", 0xd9dade),
        ("yensign.circle", "今天能花多少", "首页多了一条「今天能花 ¥x」：这个月饭钱减掉已经花的，再除以离发生活费还有几天。点开能看到怎么算的、这个月每天花了多少（一根根蓝色的光）、钱照这个速度能撑到哪天。早上三档按它的 75% / 100% / 130% 排；花得快时自动排省钱版，月底钱紧只排最便宜的（能关）。", 0x0a84ff),
        ("arrow.triangle.2.circlepath", "价钱越用越准", "吃完一顿，在「饭钱」里点一下就能改成实际花了多少。饭票会把默认价钱往你常付的挪一点，记得越多越准。", 0x0a84ff),
        ("sun.haze.fill", "周末早午饭、明天先排好", "周六周日默认早午饭合成一顿（今天不一样里能取消）。晚上首页那条会告诉你明天的饭已经排好、要花多少。囤货柜能记保质期，快过期、快吃完都会提醒。", 0xd9dade),
        ("cube.transparent.fill", "钛金属小物件", "10 个常用的页面顶上，换成了代表它的钛金属小物件：这周是 7 根钛柱（蛋白吃够的那天柱顶亮红光）、我的是光球、专属功能是 4×4 的钛块（你的类型那块亮着）、今天不一样是旋钮、首页样式是 5 片散开的玻璃、推送是铃铛、喝水是玻璃杯、囤货柜是架子、每元蛋白是一摞钛币、设置是齿轮。左右拖着能转，点一下会跳起来转一圈。", 0xd9dade),
        ("circle.circle.fill", "会动的光球和立体三环", "右上角的光球会慢慢呼吸；吃完一顿，它先变成这顿最多的那种颜色再弹一下；今天的目标都完成时，三种颜色在里面转、放出一圈光；花超了会变橙闪两下；晚上 9 点以后光变暖。点它会转一圈、说一句话。「三个圆环」首页换成立体的钛金属三环：蛋白红、热量绿、钱蓝。安慰、欢迎回来、蛋白吃够了、体重是水这几句暖心的话，也换成了光。", 0xdfe8ff),
        ("rotate.3d", "光跟着手机走", "手机一歪，玻璃卡片边上的亮光、上沿的反光、光球的高光都跟着滑，背景的光雾往反方向挪。按下卡片会陷进去，松手弹回来；列表滑到屏幕边的卡片会往后倒、变暗。专属功能从你点的那张小卡片里放大出来。首页右上角改成「这周记了几天」，漏一天也不会清零。", 0xd9dade),
        ("circle.hexagongrid.fill", "钛与光", "整个 App 换了新配色：纯黑底、磨砂玻璃卡片、钛金属银。彩色只留给数据：蛋白红、热量绿、钱蓝。设置里还能换回黑金和饭票红。", 0xd9dade),
        ("circle.circle.fill", "光球代替了管饭猫", "右上角是一颗钛金属光球。之后它会呼吸、吃饭时弹一下、变成那顿最多的颜色。「抱抱」「跳舞」换成了「写给自己的话」「猜热量」。", 0xdfe8ff),
        ("sparkles", "专属功能 · 第五批", "每型再加一个：对账单式周报、温柔的周日小结、年度目标、按桌估热量、原始数据表、小店收藏、突击补蛋白、蛋白成本趋势、我在乎什么、历史排名、带饭清单、为什么是这个数、小确幸罐子、随机挑战、冒险地图。", 0xd9dade),
        ("sparkles", "专属功能 · 第四批", "每型再加一个：常去窗口、照顾好自己、今日任务、室友生日、电锅计时、滑卡选菜、30 秒选饭、奶茶日历、最优囤货、一周一问、里程碑金牌、感谢卡、饮食小实验、心情颜色日历、冷门高蛋白、尝鲜记录。正念吃饭的金球和抽签的签筒现在是真 3D。", 0xfec500),
        ("sparkles", "专属功能 · 第三批", "每型再加一个：备份提醒、心安清单、三项指标、室友口味备忘、补剂计算、心情日签、3 秒周报、抽签吃什么、目标拆解树、1 分钟正念吃饭、作战计划、约饭卡、食物对比、梦想菜单、猜价格、小目标拆分。「吃了」按钮现在会像一张票一样翻过去。", 0xfec500),
        ("app.badge.fill", "黑金桌面图标", "设置 → 首页样式 → 配色 里可以把桌面图标换成黑金的。黑金配色里只用金和灰：卡片是实心深灰，蛋白也是金色，底栏下面垫了渐变，数字不会透出来。", 0xfec500),
        ("sparkles", "专属功能 · 第二批", "16 型每型再加一个：固定档位、报平安卡、大字看板、一键分享菜单、工具箱、夜晚暖光、蛋白能量条和「叮」的音效、每日惊喜、假如模拟、写给一个月后的自己、目标倒计时、带一句话的分享卡、冷笑话管饭猫、管饭猫抱抱、饭桌话题卡、今日灵感。每个功能页顶上都有自己的金黄立体标志。", 0xfec500),
        ("circle.lefthalf.filled", "黑金配色", "照着 Msats 重新调了色：苹果那种纯黑底、深灰卡片、金黄强调色。设置 → 首页样式 底下能换回「饭票红」。", 0xfec500),
        ("cube.fill", "每个动画都是立体的", "卡片翻过去换下一顿、按钮像压进屏幕、页面从下面翻起来、列表滑到边上像贴在圆筒上；打开软件是金黄 3D 的 fanpiao 从屏幕里拉出来，每个功能页顶上也有自己的金黄立体标志。", 0xfec500),
        ("music.note.house.fill", "真正的音乐：接 Apple Music", "首页音乐胶囊点开是完整的音乐页：热门歌单、搜歌，用 Apple Music 放（开会员听完整，没开试听 30 秒）；「音乐」App 资料库里你自己的歌单直接放。锁屏、耳机都能切歌。", 0xfa2d48),
        ("square.and.arrow.down.on.square", "导入歌单", "QQ 音乐、网易云、Spotify 等的歌单链接，或者一行一首的歌名，粘进来点「解析」，饭票去 Apple Music 里找一样的歌，存成你的歌单。", 0xff8a90),
        ("folder.fill", "本地音乐", "右上角换成「本地音乐」：从「文件」导入 mp3、m4a、flac，存在手机里离线放。原来的 5 首小曲在「饭票小曲」里。", 0xffd27a),
        ("cube.transparent.fill", "管饭猫变成真 3D 的了", "坐在卡片上沿的管饭猫是真的 3D 模型：一直呼吸、轻轻晃；手指拖着能转一圈；点一下跳起来转身、冒小爱心；手机一歪它跟着看过来。", 0xffb27a),
        ("sparkles.square.filled.on.square", "立体的动画", "按「吃了」：一只碗弹出来，鸡蛋、鸡腿、西兰花从上面掉进碗里（会弹），冒热气，彩纸炸开，一张 3D 饭票转着飞向你。全部吃完：3D 烟花在远近不同的地方炸开。", 0xff8a90),
        ("iphone.gen3.radiowaves.left.and.right", "跟着手机倾斜", "手机一歪，首页的卡片跟着微微转、背景往反方向挪，像有前后层次；人格卡上的反光跟着跑。设置 → 首页样式 底下「立体效果」能关。", 0x9ad4ff),
        ("music.note", "饭点音乐", "5 首饭票自己做的小曲：晨光煎蛋、食堂排队、三分糖、回宿舍、泡面时间。和你在听的歌混着放，跟着场景换曲；「慢慢吃」计时，到点音乐慢慢停。", 0xffb27a),
        ("sparkles", "每型专属功能 · 第一批", "16 型每型 1–2 个：饮食规则、晚安卡、任务清单、聚餐 AA、极简首页、季节主题、连击、开心日、方案对比、这周的意图、最大提升点、鼓励一句、专注定时、管饭猫的信、首页盲盒、重新开始。首页那一排能点，16 型的都能用。", 0x9a8cff),
        ("party.popper.fill", "更多动画", "吃了：米粒和小星星炸开；全部吃完：放烟花，管饭猫跳舞；场景卡一道光扫过；ENTP 每天翻牌揭晓今天的首页。开了「减弱动态效果」就不放。", 0xff8a90),
        ("clock.badge.fill", "场景回到首页了", "四种首页最上面多了一张「此刻」卡：晚上收尾排明天、发生活费、饭局、深夜饿了、赶早八、不在学校、这周很忙，点开就是原来的场景页。早上选档、饭点吃这个、过了饭点吃了吗还在主卡片上。", 0x9a8cff),
        ("wand.and.stars", "今天不一样", "首页一点：赶早八、中午 / 晚上有饭局、不舒服、这周很忙、不在学校，选了今天剩下的几顿马上重排；不舒服的那天不提超标。", 0xff8a90),
        ("theatermasks.fill", "场景按你的人格说话", "同一个场景，数据型直接给数字，温暖型先说辛苦了；J 型晚上先让你把明天排好，P 型告诉你已经排了一份、想改再点；管饭猫安静的只说一行。", 0xffd27a),
        ("sparkles.rectangle.stack.fill", "第 5 种首页：此刻场景", "原来的旧版界面放进了首页样式，变成第 5 种：打开先看「此刻」，早上选档、饭点吃什么、过了饭点补记、晚上排明天。设置 → 首页样式里选。", 0xffb27a),
        ("person.crop.square.fill", "你的饭票人格", "选你的 MBTI（不知道就做 4 道吃饭小题），首页样式、管饭猫说多少话、说话语气和提醒都会换成适合你的样子。不准随时在设置里改。", 0xff8a90),
        ("bell.badge.fill", "按类型提醒，不烦人", "每种类型每天最多几条，23 点到 7 点不推；已经吃了就不再提醒；同一种提醒连着 3 次没点开，就自动少推。设置里能预览今天会收到哪些。", 0xffd27a),
        ("shuffle", "每天换一个首页", "打开后四种首页轮着来，连着两天不会一样；喜欢今天这个就点「留着」。好几天没打开，回来只说一句「欢迎回来」，不追问之前的。", 0xa9d38f),
        ("square.grid.2x2.fill", "首页有四种样式了", "小组件墙、一张饭票、今日小票、三个圆环，都是液态玻璃。在设置里，或者首页最下面「换个首页样式」点一下就换，数据是同一份。", 0xff8a90),
        ("checkmark.bubble.fill", "首页只说一件事", "过了饭点还没记的那一顿，就在主卡片上问「吃了吗」；还在问的时候，不会再说「今天的饭都吃完了」。分享挪到了「这周」，首页只管吃饭。", 0xa9d38f),
        ("yensign.circle.fill", "钱说得更清楚", "首页写已经花了多少、全天按计划一共多少、预算多少，不会再一边说「还能花」一边说「超预算」。", 0xffd27a),
        ("drop.fill", "喝水、咖啡因、蛋白粉", "首页多了三个小方块：喝了水、咖啡点 + 就记上；蛋白粉一勺直接算进今天的蛋白。咖啡因会告诉你几点前喝完、睡觉时体内还剩多少。", 0x6cb4ff),
        ("bubble.left.fill", "管饭猫会说话了", "首页顶上，管饭猫看着今天的情况说一句：还差多少蛋白、水喝够没有、咖啡因是不是多了……点一下换一句。", 0xffb27a),
        ("face.smiling", "心情和打卡", "「这周」里记今天的心情；喝够水、吃够蛋白会自动打勾，还能自己加「练了」「早睡」，连着做到几天都记着。", 0xa9d38f),
        ("square.grid.2x2.fill", "桌面小组件", "不打开饭票也能看下一顿吃什么、还差多少蛋白；中号的点「吃了」直接记上，锁屏上也能放。在「我的 → 桌面小组件」看怎么加。", 0xff8a90),
        ("heart.fill", "接 Apple 健康", "读 Apple Watch 的活动消耗，练得多的那天多排一点吃的；吃的、喝的、体重写进「健康」。在「我的」里打开。", 0xff6b72),
        ("square.and.arrow.up.on.square", "导出全部数据", "每天吃了什么、喝了多少、心情和打卡，导出成一张表，Excel、WPS 都能打开。", 0x8fb8e8),
        ("lightbulb.fill", "第一次用有提示", "第一次打开时，会指给你看「吃了」、喝水和管饭猫怎么用。", 0xd9c38a),
        ("hand.tap.fill", "用起来更顺了", "按什么都会缩一下、有回应；点「吃了」马上变成绿色的勾，卡片收起来、下一顿浮上来，上面的数字一位一位滚下去。", 0xa9d38f),
        ("rectangle.compress.vertical", "往下滑，大数字收到顶上", "滑下去时「还差多少蛋白」缩成顶上一条玻璃小胶囊，点一下回到最上面。", 0xff8a90),
        ("arrow.up.left.and.arrow.down.right", "从哪点开，就从哪放大", "一顿饭的详细、换一个、记一笔，都是从你点的那个框里放大出来，关上时缩回去。", 0x8fb8e8),
        ("bolt.fill", "不卡了", "管饭猫的呼吸、存数据、算统计都不再抢滑动的时间；支持高刷屏的手机按 120 帧动。", 0xffb27a),
        ("arrow.uturn.backward.circle", "想用回旧版？", "「我的」或设置里打开「用旧版界面」，就回到 5.1 的红卡片那一套；数据是同一份，随时能切回来。", 0xd9c38a),
        ("fork.knife", "首页重新做了", "打开就告诉你下一顿吃什么、吃多少、多少钱，吃完点一下「吃了」。打开时不再先挡一个场景页。", 0xff6b72),
        ("plus.circle.fill", "底栏上面多了「记一笔」", "吃了别的随时能记：打「黄焖鸡」这种外面的菜也搜得到，还能拍照、按一半记。后面几顿会自动补回来。", 0xa9d38f),
        ("chart.bar.fill", "「这周」和「我的」", "这周：每天蛋白吃够没有、花了多少钱。囤货柜、学堂、体重这些都挪进了「我的」。", 0x8fb8e8),
        ("pawprint", "管饭猫来啦", "首页卡片上沿坐着一只猫：早上伸懒腰、白天招手喊你吃饭、晚上犯困，今天都吃完了它会欢呼。", 0xffb27a),
        ("sunrise.fill", "不同钟点不一样", "早上还没定今天吃哪档，首页先给你三档选；过了饭点还没记，先问一句「吃了吗」。", 0xff8a90),
        ("face.smiling", "痘痘分 · 炎症分", "每样吃的都按证据强弱算分；还能打开「少长痘模式」，排饭时自动避开升糖快的。", 0x8fcaa5),
        ("clock", "按你自己的饭点", "设置里改三餐时间、每月饭钱、发生活费的日子；到点轻轻提醒。", 0xd9c38a),
        ("square.and.arrow.up", "分享卡片", "今天吃了什么、这一周怎么样，做成一张好看的图。", 0x93b6d9),
        ("waveform", "跟 Siri 说", "「饭票今天还能吃多少」——不用打开 App 就知道。", 0xa9a6d6),
        ("externaldrive", "备份数据", "换手机、重装前，在设置里存成一个文件。", 0xa9c79a),
    ]

    static var current: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? ""
    }

    /// 这个版本还没看过（截图时不弹，除非 -fpWhatsNew）。existing：已经在用的人（有身体资料）
    static func due(existing: Bool) -> Bool {
        if LaunchArgs.has("-fpWhatsNew") { return true }
        if ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("-fp") }) { return false }
        let seen = UserDefaults.standard.string(forKey: "fp.seenVersion")
        if seen == nil && !existing {
            // 第一次装：不打扰，直接记下来
            UserDefaults.standard.set(current, forKey: "fp.seenVersion")
            return false
        }
        return seen != current
    }

    /// 打开 App 时就已经有身体资料（老用户）；新装的人填完资料不弹
    static var existingAtLaunch = false

    static func markSeen() { UserDefaults.standard.set(current, forKey: "fp.seenVersion") }
}

struct WhatsNewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var shown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("饭票 \(WhatsNew.current)").font(.subheadline.weight(.semibold)).foregroundStyle(hx(0xff8a90))
                .padding(.top, 34)
            Text("这次更新了什么").font(.system(size: 32, weight: .black)).padding(.top, 6)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(Array(WhatsNew.items.enumerated()), id: \.offset) { i, x in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: x.0)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(hx(x.3))
                                .frame(width: 44, height: 44)
                                .glassCard(cornerRadius: 14)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(x.1).font(.headline)
                                Text(x.2).font(.subheadline).foregroundStyle(Palette.ink2).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .opacity(shown ? 1 : 0)
                        .offset(y: shown ? 0 : 24)
                        .blur(radius: shown ? 0 : 8)
                        .animation(.spring(response: 0.6, dampingFraction: 0.86).delay(0.08 * Double(i) + 0.15), value: shown)
                    }
                }
                .padding(.top, 26)
            }
            .scrollIndicators(.hidden)
            Button {
                WhatsNew.markSeen()
                dismiss()
            } label: {
                Text("知道了").font(.headline).frame(maxWidth: .infinity).frame(height: 52)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white)
            .glassCard(cornerRadius: 26, tint: hx(0xe5404a).opacity(0.55), interactive: true)
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 24)
        .onAppear { shown = true }
        .onDisappear { WhatsNew.markSeen() }
    }
}
