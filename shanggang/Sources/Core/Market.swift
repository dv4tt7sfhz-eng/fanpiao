import Foundation

// 市场：自带的训练、多周计划、教程、活动。都在手机里，不用联网。
struct Single: Identifiable, Hashable { var id: String, name: String, part: String, level: String, photo: String, about: String, items: [PlanItem] }
struct Program: Identifiable, Hashable {
    var id: String, name: String, photo: String, level: String, about: String
    var weeks: [[String?]]         // 一周七天，写训练或者课的编号
    var perWeek: Int { weeks.first?.compactMap { $0 }.count ?? 0 }
}
struct Article: Identifiable, Hashable { var id: String, title: String, photo: String, body: [String] }
struct Challenge: Identifiable, Hashable {
    enum Kind { case streak, lifts, km, early }
    var id: String, name: String, about: String, photo: String, kind: Kind, days: Int, goal: Double
}

enum Market {
    private static func i(_ e: String, _ s: Int, _ r: Int, _ rest: Int = 60) -> PlanItem { PlanItem(ex: e, sets: s, reps: r, rest: rest) }
    static let singles: [Single] = [
        .init(id: "m-rear", name: "肩膀后面先练", part: "肩", level: "进阶", photo: "shoulder", about: "平时推得多、背有点驼的人，先把肩膀后面练起来。", items: [i("rearfly", 4, 12), i("closepull", 3, 12), i("lateral", 4, 12), i("dbpress", 3, 10, 90), i("pulldown", 3, 12), i("plank", 3, 40)]),
        .init(id: "m-side", name: "肩膀练宽，不往上推", part: "肩", level: "入门", photo: "shoulder", about: "一往上推肩膀就不舒服的人做这个。重量要轻。", items: [i("lateral", 5, 15), i("rearfly", 4, 15), i("closepull", 3, 12), i("pushdown", 3, 12), i("dbcurl", 3, 12)]),
        .init(id: "m-wide", name: "背练宽", part: "背", level: "进阶", photo: "pull", about: "往下拉的动作为主。", items: [i("pullup", 4, 6, 90), i("pulldown", 4, 10, 90), i("closepull", 3, 12), i("dbrow", 3, 10), i("dbcurl", 3, 12)]),
        .init(id: "m-thick", name: "背练厚", part: "背", level: "进阶", photo: "pull", about: "往回拉的动作为主。腰不舒服先别做。", items: [i("row", 4, 8, 90), i("dbrow", 4, 10), i("pulldown", 3, 10), i("rearfly", 3, 12), i("hammer", 3, 12)]),
        .init(id: "m-chest", name: "胸：先重后轻", part: "胸", level: "进阶", photo: "push", about: "卧推放第一个，力气最足的时候做。", items: [i("bench", 5, 5, 120), i("dbbench", 4, 10, 90), i("fly", 3, 12), i("closebench", 3, 10, 90), i("pushdown", 3, 12)]),
        .init(id: "m-glute", name: "臀推日", part: "臀", level: "入门", photo: "legs", about: "主要练臀，膝盖压力小。", items: [i("hipthrust", 5, 10, 90), i("rdl", 4, 10, 90), i("bridge", 3, 20), i("legcurl", 3, 12), i("plank", 3, 40)]),
        .init(id: "m-knee", name: "膝盖舒服的练腿", part: "腿", level: "入门", photo: "legs", about: "没有深蹲和弓步。膝盖一直疼要去看医生。", items: [i("rdl", 4, 10, 90), i("hipthrust", 4, 10, 90), i("legcurl", 4, 12), i("bridge", 3, 20), i("calf", 3, 15)]),
        .init(id: "m-squat", name: "深蹲日", part: "腿", level: "进阶", photo: "legs", about: "五组五次，慢慢加重量。", items: [i("squat", 5, 5, 150), i("frontsquat", 3, 8, 120), i("rdl", 3, 10, 90), i("legext", 3, 12), i("legraise", 3, 12)]),
        .init(id: "m-arm", name: "手臂日", part: "手臂", level: "入门", photo: "arm", about: "前面和后面轮着练。", items: [i("closebench", 4, 8, 90), i("bbcurl", 4, 10), i("pushdown", 3, 12), i("hammer", 3, 12), i("overhead", 3, 12), i("dbcurl", 3, 12)]),
        .init(id: "m-core", name: "肚子一刻钟", part: "腹", level: "入门", photo: "pushup", about: "只要一块垫子。", items: [i("plank", 3, 40, 30), i("liftleg", 3, 12, 30), i("sideplank", 2, 30, 30), i("crunch", 3, 15, 30), i("climber", 3, 30, 30)]),
        .init(id: "m-dorm", name: "宿舍徒手练全身", part: "全身", level: "入门", photo: "pushup", about: "不用器械，动作都很安静，不吵楼下。", items: [i("airsquat", 4, 20, 45), i("pushup", 4, 12, 60), i("bwlunge", 3, 12, 45), i("superman", 3, 15, 45), i("bridge", 3, 20, 45), i("plank", 3, 40, 45)]),
        .init(id: "m-sweat", name: "徒手出一身汗", part: "全身", level: "进阶", photo: "pushup", about: "歇得短，心跳会很快。有跳的动作，找个能跳的地方。", items: [i("burpee", 4, 10, 45), i("climber", 4, 40, 30), i("airsquat", 4, 25, 30), i("pushup", 4, 15, 45), i("sideplank", 2, 40, 30)]),
        .init(id: "m-first", name: "第一次去健身房", part: "全身", level: "入门", photo: "pull", about: "全是固定器械，坐好就能做，不用怕砸到自己。每台先调座椅，再从最轻的试。", items: [i("legpress", 3, 12, 90), i("chestpress", 3, 12, 90), i("pulldown", 3, 12, 90), i("machinerow", 3, 12), i("shoulderpress", 2, 12), i("legcurl", 2, 12), i("crunchm", 2, 15)]),
        .init(id: "m-cable", name: "一个龙门架练全身", part: "全身", level: "入门", photo: "arm", about: "人多的时候，占一个龙门架就够了。滑轮从高到低排好，不用来回调。", items: [i("straightpull", 3, 12), i("ropepush", 3, 12), i("cablemid", 3, 12), i("cablerow1", 3, 12), i("pallof", 2, 10), i("cablecurl", 3, 12), i("pullthrough", 3, 15)]),
        .init(id: "m-fullA", name: "全身 A", part: "全身", level: "入门", photo: "legs", about: "一次把大的地方都练到。和全身 B 轮着做。", items: [i("squat", 3, 8, 120), i("bench", 3, 8, 90), i("pulldown", 3, 10, 90), i("lateral", 3, 12), i("plank", 3, 40)]),
        .init(id: "m-fullB", name: "全身 B", part: "全身", level: "入门", photo: "pull", about: "和全身 A 轮着做。", items: [i("rdl", 3, 10, 90), i("dbpress", 3, 10, 90), i("dbrow", 3, 10), i("hipthrust", 3, 10, 90), i("legraise", 3, 10)]),
        .init(id: "m-upA", name: "上半身 A", part: "上半身", level: "进阶", photo: "push", about: "推的重，拉的轻。", items: [i("bench", 4, 6, 120), i("row", 3, 10, 90), i("dbpress", 3, 10, 90), i("closepull", 3, 12), i("lateral", 3, 15), i("pushdown", 3, 12)]),
        .init(id: "m-upB", name: "上半身 B", part: "上半身", level: "进阶", photo: "pull", about: "拉的重，推的轻。", items: [i("pullup", 4, 6, 120), i("dbbench", 3, 10, 90), i("row", 4, 8, 90), i("fly", 3, 12), i("rearfly", 3, 15), i("bbcurl", 3, 12)]),
        .init(id: "m-low", name: "下半身", part: "腿", level: "进阶", photo: "legs", about: "深蹲和硬拉都有，做完好好吃饭。", items: [i("squat", 4, 6, 120), i("rdl", 4, 8, 90), i("bulgarian", 3, 10), i("legcurl", 3, 12), i("calf", 4, 15, 45), i("legraise", 3, 12)])
    ]
    static let map = Dictionary(uniqueKeysWithValues: singles.map { ($0.id, $0) })

    private static func same(_ n: Int, _ w: [String?]) -> [[String?]] { Array(repeating: w, count: n) }
    static let programs: [Program] = [
        .init(id: "g-first5k", name: "跑完第一个五公里", photo: "run", level: "入门", about: "从跑一分钟走两分钟开始，六周以后能一直跑完五公里。", weeks: [
            ["r-first", nil, "r-first", nil, nil, "r-first", nil], ["r-first", nil, "r-first", nil, nil, "r-second", nil], ["r-second", nil, "r-second", nil, nil, "r-second", nil],
            ["r-second", nil, "r-wake", nil, nil, "r-wake", nil], ["r-wake", nil, "r-night", nil, nil, "r-30", nil], ["r-night", nil, "r-30", nil, nil, "r-5k", nil]]),
        .init(id: "g-3to5", name: "从三公里到五公里", photo: "morning", level: "入门", about: "现在能一口气跑三公里的人，六周加到五公里。", weeks: [
            ["r-wake", nil, "r-night", nil, "r-wake", nil, "r-30"], ["r-night", nil, "r-fartlek", nil, "r-wake", nil, "r-30"], ["r-night", nil, "r-fartlek", nil, "r-night", nil, "r-30"],
            ["r-30", nil, "r-fartlek", nil, "r-night", nil, "r-40"], ["r-30", nil, "r-tempo", nil, "r-night", nil, "r-40"], ["r-night", nil, "r-wake", nil, nil, nil, "r-5k"]]),
        .init(id: "g-10k", name: "跑满十公里", photo: "longroad", level: "进阶", about: "已经能轻松跑五公里的人，八周练到十公里。", weeks: [
            ["r-30", "r-tempo", nil, "r-30", nil, "r-night", "r-40"], ["r-30", "r-fartlek", nil, "r-30", nil, "r-night", "r-40"], ["r-30", "r-tempo", nil, "r-40", nil, "r-night", "r-60"], ["r-30", "r-wake", nil, "r-30", nil, nil, "r-40"],
            ["r-30", "r-8x400", nil, "r-40", nil, "r-night", "r-60"], ["r-30", "r-tempo", nil, "r-40", nil, "r-night", "r-60"], ["r-30", "r-hill", nil, "r-40", nil, "r-night", "r-60"], ["r-30", "r-wake", nil, "r-night", nil, nil, "r-60"]]),
        .init(id: "g-sub20", name: "五公里跑进二十分钟", photo: "interval", level: "进阶", about: "给现在能跑进二十三分钟左右的人。两次强度，其他都慢慢跑。做不到不要硬撑，先跟上一个计划。", weeks: [
            ["r-40", "r-8x400", nil, "r-40", "r-tempo", nil, "r-60"], ["r-40", "r-hill", nil, "r-40", "r-tempo", nil, "r-60"], ["r-40", "r-8x400", nil, "r-60", "r-tempo", nil, "r-90"], ["r-30", "r-fartlek", nil, "r-30", nil, nil, "r-5k"],
            ["r-40", "r-8x400", nil, "r-60", "r-tempo", nil, "r-90"], ["r-40", "r-hill", nil, "r-60", "r-tempo", nil, "r-90"], ["r-40", "r-8x400", nil, "r-40", "r-tempo", nil, "r-60"], ["r-30", "r-fartlek", nil, "r-wake", nil, nil, "r-5k"]]),
        .init(id: "g-full3", name: "一周三练，全身", photo: "legs", level: "入门", about: "刚开始练，或者一周只有三天有空。", weeks: same(4, ["m-fullA", nil, "m-fullB", nil, "m-fullA", nil, nil])),
        .init(id: "g-ppl", name: "推、拉、腿", photo: "push", level: "入门", about: "一天推，一天拉，一天腿。最好记的分法。", weeks: same(4, ["push", nil, "pull", nil, "legs", nil, nil])),
        .init(id: "g-gluteup", name: "臀腿两次，上半身一次", photo: "legs", level: "入门", about: "想把臀腿练好，上半身也不丢。", weeks: same(4, ["m-glute", nil, "m-upA", nil, nil, "legs", nil])),
        .init(id: "g-ul4", name: "上下半身四练", photo: "pull", level: "进阶", about: "上半身两次，下半身两次，练满四周再换。", weeks: same(4, ["m-upA", "m-low", nil, "m-upB", "m-squat", nil, nil])),
        .init(id: "g-hybrid", name: "跑步和力量都要", photo: "stairs", level: "进阶", about: "三次力量，两次跑步，长跑和练腿隔开。", weeks: same(4, ["m-upA", "r-tempo", nil, "m-low", nil, "m-upB", "r-60"])),
        .init(id: "g-dorm", name: "宿舍四周", photo: "pushup", level: "入门", about: "不用出门，不用器械。", weeks: same(4, ["m-dorm", nil, "m-core", nil, "m-dorm", "m-sweat", nil]))
    ]
    static let challenges: [Challenge] = [
        .init(id: "a-7", name: "连着动七天", about: "每天练一次，或者跑、走、骑一次都算。", photo: "rope", kind: .streak, days: 14, goal: 7),
        .init(id: "a-12", name: "三十天练十二次", about: "只算力量训练。", photo: "legs", kind: .lifts, days: 30, goal: 12),
        .init(id: "a-50", name: "三十天跑五十公里", about: "跑步和走路的公里数加起来。", photo: "longroad", kind: .km, days: 30, goal: 50),
        .init(id: "a-am", name: "早上动五次", about: "早上九点以前开始的才算。", photo: "morning", kind: .early, days: 21, goal: 5)
    ]
    static let articles: [Article] = [
        .init(id: "t-weight", title: "第一次练，选多重", photo: "arm", body: ["先选一个很轻的重量，做十二次。", "做完觉得还能再做五六次，就加一点。", "做到最后两次有点吃力，但是动作没有变形，这个重量就对了。", "宁可轻一点。前两周是在学动作，不是在比力气。"]),
        .init(id: "t-warm", title: "怎么热身", photo: "rope", body: ["先走路、跳绳或者骑车五分钟，身体微微出汗。", "再用很轻的重量，把今天第一个动作做一两组。比如深蹲六十公斤，先用空杆做十次，再用四十公斤做五次。", "热身组不用记。", "天冷的时候热身要久一点。"]),
        .init(id: "t-rest", title: "组间歇多久", photo: "stretch", body: ["深蹲、硬拉、卧推这种大动作，歇一分半到三分钟。", "弯举、侧平举这种小动作，歇一分钟左右。", "歇到呼吸平稳了再做下一组。歇太短，下一组会做不满。"]),
        .init(id: "t-days", title: "一周练几天", photo: "legs", body: ["刚开始，三天就够。中间隔一天。", "练了几个月，可以加到四天。", "练得再多，也要每周留出完全不练的一天。", "同一个地方，练完最好歇两天再练。"]),
        .init(id: "t-more", title: "什么时候加重量", photo: "push", body: ["每一组都做满了次数，下次就加一点。", "上半身一次加一到两公斤半，下半身一次加两公斤半到五公斤。", "加了以后做不满，很正常，下次还用这个重量。", "上杠会帮你记着，到时候会告诉你。"]),
        .init(id: "t-hr", title: "跑步要多快", photo: "morning", body: ["大部分时间都要慢：能说完整的一句话。", "一周只有一两次跑得快。", "老是跑得很喘，反而进步慢，还容易受伤。", "想把心率降下来，就多跑慢的、时间长的。"]),
        .init(id: "t-sore", title: "第二天很酸怎么办", photo: "stretch", body: ["第一次练，或者换了新动作，酸一两天很正常。", "可以散步、慢慢骑车、轻轻拉伸，会舒服一点。", "酸的地方先不练，练别的地方。", "如果是一个点很疼、肿起来，或者好几天都不好，就不是普通的酸，要去看医生。"]),
        .init(id: "t-safe", title: "这几件事别做", photo: "barbell", body: ["一个人不要冲最重的卧推。没有人保护，就用哑铃。", "头晕、胸口疼、喘不上气，马上停下来。", "发烧、没睡好、空着肚子的时候，不要练重的。", "杠铃两边的卡扣每次都要夹好。"])
    ]
    // 收藏、分享时用的名字
    static func name(_ id: String) -> String? { map[id]?.name ?? Cardio.map[id]?.name ?? programs.first { $0.id == id }?.name ?? articles.first { $0.id == id }?.title }
}
