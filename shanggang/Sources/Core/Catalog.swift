import Foundation

// 动作库和三套现成的训练。照片按器材分，只收有照片的动作。
enum Catalog {
    static let all: [Exercise] = [
        // 腿、臀
        .init(id: "squat", name: "深蹲", part: .leg, what: "大腿、臀", main: [.leg, .glute], also: [.core], gear: .barbell, photo: "rack", start: 20, step: 2.5, stress: [.knee, .waist],
              how: ["杠铃放在肩膀后面的肉上，不要压在脖子骨头上。两脚和肩一样宽，脚尖稍微朝外。", "吸一口气，肚子绷紧，屁股往后往下坐，蹲到大腿和地面差不多平。", "脚掌踩稳地面站起来，膝盖一直对着脚尖，不要往里夹。"]),
        .init(id: "frontsquat", name: "前蹲", part: .leg, what: "大腿前侧、臀", main: [.leg], also: [.glute, .core], gear: .barbell, photo: "rack", start: 20, step: 2.5, stress: [.knee, .waist],
              how: ["杠铃放在肩膀前面，手肘抬高，大臂和地面差不多平。", "身体保持直立往下蹲，手肘不要掉。", "脚掌踩稳地面站起来。"]),
        .init(id: "rdl", name: "罗马尼亚硬拉", part: .leg, what: "大腿后侧、臀", main: [.leg, .glute], also: [.back], gear: .barbell, photo: "bar", start: 20, step: 2.5, stress: [.waist],
              how: ["站着拿杠铃，膝盖微微弯，后面这个角度不变。", "屁股往后推，杠铃贴着腿往下滑，感到大腿后面拉紧就停。", "屁股往前收，站直。整个过程背要平，不能弓。"]),
        .init(id: "deadlift", name: "硬拉", part: .leg, what: "臀、大腿后侧、背", main: [.glute, .leg, .back], also: [.arm], gear: .barbell, photo: "bar", start: 40, step: 5, stress: [.waist],
              how: ["脚的中间在杠铃正下面，弯腰抓住杠铃，小腿轻轻碰到杠。", "挺胸，背拉平，肚子绷紧。", "用脚蹬地站起来，杠铃一直贴着腿。放下去的时候也要慢。"]),
        .init(id: "hipthrust", name: "臀推", part: .leg, what: "臀", main: [.glute], also: [.leg], gear: .barbell, photo: "hip", start: 20, step: 5, stress: [],
              how: ["肩胛骨下面靠着凳子边，杠铃放在胯上，垫一块软垫。", "脚踩稳，把屁股顶起来，顶到大腿和身体成一条直线。", "在最上面夹紧屁股停一秒，再慢慢放下。"]),
        .init(id: "legext", name: "腿屈伸", part: .leg, what: "大腿前侧", main: [.leg], gear: .machine, photo: "legext", start: 15, step: 5, stress: [.knee],
              how: ["坐好，膝盖弯的地方对准机器的转轴，滚筒放在脚踝上面。", "把小腿往上抬，抬到腿快要伸直。", "慢慢放下来，不要让重量砸下去。"]),
        .init(id: "legcurl", name: "腿弯举", part: .leg, what: "大腿后侧", main: [.leg], gear: .machine, photo: "legext", start: 15, step: 5, stress: [],
              how: ["坐好，滚筒放在小腿后面、脚跟上面一点。", "用大腿后面的力把小腿往下往后勾。", "慢慢放回去，一直保持有力。"]),
        .init(id: "bulgarian", name: "保加利亚分腿蹲", part: .leg, what: "大腿、臀", main: [.leg, .glute], gear: .dumbbell, perSide: true, photo: "db", start: 5, step: 2, stress: [.knee],
              how: ["一只脚放在后面的凳子上，前脚往前站一大步。", "直着往下蹲，蹲到前面大腿和地面差不多平。", "前脚踩稳站起来。一边做完再换另一边。"]),
        .init(id: "lunge", name: "哑铃弓步走", part: .leg, what: "大腿、臀", main: [.leg, .glute], gear: .dumbbell, perSide: true, photo: "db", start: 5, step: 2, stress: [.knee],
              how: ["两手拿哑铃垂在身体两边。", "往前迈一大步，后面的膝盖快碰到地面就停。", "前脚用力站起来，接着迈另一只脚。"]),
        .init(id: "sumo", name: "哑铃相扑蹲", part: .leg, what: "大腿内侧、臀", main: [.leg, .glute], gear: .dumbbell, photo: "db", start: 10, step: 2, stress: [.knee],
              how: ["两脚站得比肩宽很多，脚尖朝外。", "两手一起拿一个哑铃，垂在两腿中间。", "直着往下蹲，再站起来，在上面夹一下屁股。"]),
        .init(id: "calf", name: "杠铃提踵", part: .leg, what: "小腿", main: [.leg], gear: .barbell, photo: "rack", start: 20, step: 5, stress: [.waist],
              how: ["扛着杠铃站直，前脚掌踩稳。", "脚跟尽量抬高，停一秒。", "慢慢放下。"]),
        .init(id: "bridge", name: "臀桥", part: .leg, what: "臀", main: [.glute], gear: .body, photo: "mat", start: 0, step: 0,
              how: ["躺在垫子上，膝盖弯起来，脚踩地。", "把屁股顶起来，夹紧停一秒。", "慢慢放下，屁股快碰到地就再顶。"]),
        // 胸
        .init(id: "bench", name: "卧推", part: .chest, what: "胸、手臂后侧", main: [.chest], also: [.arm, .shoulder], gear: .barbell, photo: "bench", start: 20, step: 2.5,
              how: ["躺下，眼睛在杠铃正下面，两边肩胛骨往中间夹紧。", "杠铃慢慢放到胸口，手肘不要张得太开。", "推起来到手臂伸直。重的时候一定找人在旁边保护。"]),
        .init(id: "closebench", name: "窄距卧推", part: .chest, what: "手臂后侧、胸", main: [.arm, .chest], also: [.shoulder], gear: .barbell, photo: "bench", start: 20, step: 2.5,
              how: ["两手和肩一样宽，不用更窄。", "手肘贴近身体，把杠铃放到胸口下面一点。", "用手臂后面的力推起来。"]),
        .init(id: "dbbench", name: "哑铃卧推", part: .chest, what: "胸、手臂后侧", main: [.chest], also: [.arm, .shoulder], gear: .dumbbell, photo: "db", start: 7.5, step: 2.5,
              how: ["躺在平凳上，哑铃举在胸口上面。", "慢慢往下放，放到大臂和凳子差不多平。", "往上往里推，两个哑铃不要撞。"]),
        .init(id: "fly", name: "哑铃飞鸟", part: .chest, what: "胸", main: [.chest], gear: .dumbbell, photo: "db", start: 5, step: 1, stress: [.shoulder],
              how: ["躺着，手臂微微弯，像抱着一棵大树。", "两手往两边打开，感到胸拉开就停。", "用胸的力抱回来。这个动作不用重。"]),
        .init(id: "pushup", name: "俯卧撑", part: .chest, what: "胸、手臂后侧", main: [.chest], also: [.arm, .core], gear: .body, photo: "push", start: 0, step: 0,
              how: ["手比肩宽一点，身体从头到脚一条直线。", "往下放到胸快碰到地。", "推起来，肚子一直绷紧，腰不要塌。"]),
        // 背
        .init(id: "pullup", name: "引体向上", part: .back, what: "背、手臂前侧", main: [.back], also: [.arm], gear: .body, photo: "pull", start: 0, step: 2.5,
              how: ["手比肩宽一点抓住单杠，手心朝前。", "先把肩膀往下沉，再把胸往杠上拉。", "下巴过杠以后慢慢放下，手臂快伸直就停。做不到就先练高位下拉。"]),
        .init(id: "chinup", name: "反手引体", part: .back, what: "背、手臂前侧", main: [.back, .arm], gear: .body, photo: "pull", start: 0, step: 2.5,
              how: ["手和肩一样宽抓住单杠，手心朝自己。", "把胸往杠上拉，手肘往下走。", "慢慢放下来。"]),
        .init(id: "pulldown", name: "高位下拉", part: .back, what: "背、手臂前侧", main: [.back], also: [.arm], gear: .machine, photo: "lat", start: 20, step: 5,
              how: ["坐好，腿顶住垫子，手比肩宽抓住横杆。", "胸挺起来，把横杆拉到锁骨下面。", "慢慢放回去，不要被重量拽起来。"]),
        .init(id: "closepull", name: "窄握下拉", part: .back, what: "背、手臂前侧", main: [.back], also: [.arm], gear: .machine, photo: "lat", start: 20, step: 5,
              how: ["两手靠近一点抓住横杆。", "手肘贴着身体往下拉，拉到胸口上面。", "慢慢放回去，感到背拉开。"]),
        .init(id: "row", name: "杠铃划船", part: .back, what: "背、手臂前侧", main: [.back], also: [.arm], gear: .barbell, photo: "bar", start: 20, step: 2.5, stress: [.waist],
              how: ["拿着杠铃，屁股往后，身体往前倾，背要平。", "把杠铃拉到肚子，手肘往后走。", "慢慢放下。身体不要跟着晃。"]),
        .init(id: "dbrow", name: "哑铃划船", part: .back, what: "背、手臂前侧", main: [.back], also: [.arm], gear: .dumbbell, perSide: true, photo: "db", start: 7.5, step: 2.5,
              how: ["一只手和一条腿撑在凳子上，背放平。", "另一只手把哑铃往腰的方向拉。", "慢慢放下。一边做完再换另一边。"]),
        // 肩
        .init(id: "dbpress", name: "哑铃推举", part: .shoulder, what: "肩、手臂后侧", main: [.shoulder], also: [.arm], gear: .dumbbell, photo: "db", start: 5, step: 2, stress: [.shoulder],
              how: ["坐直，背靠好，哑铃举在耳朵两边。", "往上推到手臂快伸直。", "慢慢放回耳朵旁边。腰不要往前拱。"]),
        .init(id: "ohp", name: "杠铃推举", part: .shoulder, what: "肩、手臂后侧", main: [.shoulder], also: [.arm, .core], gear: .barbell, photo: "rack", start: 20, step: 2.5, stress: [.shoulder, .waist],
              how: ["站直，杠铃放在锁骨前面，手比肩宽一点。", "肚子和屁股绷紧，把杠铃推过头顶。", "慢慢放回来，不要往后仰。"]),
        .init(id: "lateral", name: "哑铃侧平举", part: .shoulder, what: "肩膀侧面", main: [.shoulder], gear: .dumbbell, photo: "db", start: 3, step: 1, stress: [.shoulder],
              how: ["两手拿哑铃垂在身体两边，手肘微微弯。", "往两边抬到和肩一样高。", "慢慢放下，不要甩。这个动作不用重。"]),
        .init(id: "rearfly", name: "俯身飞鸟", part: .shoulder, what: "肩膀后面、背", main: [.shoulder], also: [.back], gear: .dumbbell, photo: "db", start: 3, step: 1, stress: [.waist, .shoulder],
              how: ["身体往前倾，背放平，哑铃垂在下面。", "手臂往两边打开，像鸟张开翅膀。", "慢慢放下。"]),
        // 手臂
        .init(id: "bbcurl", name: "杠铃弯举", part: .arm, what: "手臂前侧", main: [.arm], gear: .barbell, photo: "bar", start: 20, step: 2.5,
              how: ["站直拿杠铃，手心朝前，手肘贴着身体。", "把杠铃弯起来到胸口前面。", "慢慢放下，身体不要晃。空杆太重就换哑铃弯举。"]),
        .init(id: "dbcurl", name: "哑铃弯举", part: .arm, what: "手臂前侧", main: [.arm], gear: .dumbbell, photo: "db", start: 5, step: 1,
              how: ["站直，手肘贴着身体，手心朝前。", "把哑铃弯到肩膀前面。", "慢慢放下，放到手臂快伸直。"]),
        .init(id: "hammer", name: "锤式弯举", part: .arm, what: "手臂前侧、小臂", main: [.arm], gear: .dumbbell, photo: "db", start: 5, step: 1,
              how: ["像拿锤子一样拿哑铃，手心朝里。", "手肘不动，把哑铃弯上来。", "慢慢放下。"]),
        .init(id: "overhead", name: "哑铃颈后臂屈伸", part: .arm, what: "手臂后侧", main: [.arm], gear: .dumbbell, photo: "db", start: 5, step: 2, stress: [.shoulder],
              how: ["两手一起托住一个哑铃，举过头顶。", "手肘不动，把哑铃放到脑袋后面。", "用手臂后面的力举回去。"]),
        .init(id: "pushdown", name: "绳索下压", part: .arm, what: "手臂后侧", main: [.arm], gear: .machine, photo: "lat", start: 10, step: 2.5,
              how: ["站在高位拉力前面，手肘夹在身体两边。", "把横杆往下压到手臂伸直，停一秒。", "慢慢放回来，手肘不要往前跑。"]),
        // 腹
        .init(id: "legraise", name: "悬垂举腿", part: .core, what: "肚子", main: [.core], gear: .body, photo: "pull", start: 0, step: 0,
              how: ["抓住单杠挂着，身体不要晃。", "用肚子的力把腿抬起来，抬到和地面差不多平。", "慢慢放下。太难就先弯着膝盖抬。"]),
        .init(id: "crunch", name: "卷腹", part: .core, what: "肚子", main: [.core], gear: .body, photo: "mat", start: 0, step: 0, stress: [.waist],
              how: ["躺在垫子上，膝盖弯起来。", "用肚子的力把肩膀卷离地面，腰还贴着地。", "慢慢放下，手不要拉脖子。"]),
        .init(id: "plank", name: "平板支撑", part: .core, what: "肚子、腰", main: [.core], gear: .body, seconds: true, photo: "mat", start: 0, step: 0,
              how: ["小臂撑地，手肘在肩膀正下面。", "从头到脚一条直线，肚子和屁股绷紧。", "正常呼吸，腰一塌就停。"]),
        // 徒手：不用器械，宿舍里就能做
        .init(id: "airsquat", name: "徒手深蹲", part: .leg, what: "大腿、臀", main: [.leg, .glute], gear: .body, photo: "mat", start: 0, step: 0, stress: [.knee],
              how: ["两脚和肩一样宽，手放在胸前。", "屁股往后往下坐，蹲到大腿和地面差不多平。", "站起来，膝盖对着脚尖。"]),
        .init(id: "bwlunge", name: "徒手弓步蹲", part: .leg, what: "大腿、臀", main: [.leg, .glute], gear: .body, perSide: true, photo: "mat", start: 0, step: 0, stress: [.knee],
              how: ["往前迈一大步。", "直着往下蹲，后面的膝盖快碰到地就停。", "前脚用力站回来，换另一边。"]),
        .init(id: "narrowpush", name: "窄距俯卧撑", part: .arm, what: "手臂后侧、胸", main: [.arm, .chest], gear: .body, photo: "push", start: 0, step: 0,
              how: ["手和肩一样宽，手肘贴近身体。", "往下放到胸快碰到地。", "推起来。太难就把膝盖放在地上做。"]),
        .init(id: "superman", name: "俯卧两头起", part: .back, what: "后背、臀", main: [.back], also: [.glute], gear: .body, photo: "mat", start: 0, step: 0, stress: [.waist],
              how: ["趴在垫子上，手往前伸直。", "手和脚同时抬离地面一点点，停一秒。", "慢慢放下，不要猛地往上甩。"]),
        .init(id: "climber", name: "登山跑", part: .core, what: "肚子、心肺", main: [.core], also: [.leg], gear: .body, seconds: true, photo: "push", start: 0, step: 0,
              how: ["像俯卧撑一样撑好，手在肩膀正下面。", "两条腿轮流往胸前收，像在原地跑。", "屁股不要抬高，一直呼吸。"]),
        .init(id: "burpee", name: "波比跳", part: .core, what: "全身、心肺", main: [.core, .leg], also: [.chest], gear: .body, photo: "push", start: 0, step: 0, stress: [.knee, .waist],
              how: ["蹲下，手撑地，两脚往后跳成撑的姿势。", "两脚跳回来，站起来往上跳一下。", "落地要轻，膝盖微微弯。楼下有人就不跳，改成走回来。"]),
        .init(id: "sideplank", name: "侧平板支撑", part: .core, what: "腰两边", main: [.core], gear: .body, seconds: true, perSide: true, photo: "mat", start: 0, step: 0, stress: [.shoulder],
              how: ["侧躺，小臂撑地，手肘在肩膀正下面。", "把腰抬起来，从头到脚一条直线。", "撑到时间换另一边。"]),
        .init(id: "liftleg", name: "仰卧抬腿", part: .core, what: "肚子下面", main: [.core], gear: .body, photo: "mat", start: 0, step: 0, stress: [.waist],
              how: ["躺平，手放在屁股两边。", "两腿并拢抬起来，抬到和地面垂直。", "慢慢放下，脚不要碰地。腰一直贴着地。"])
    ]
    static let map = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    private static func i(_ ex: String, _ s: Int, _ r: Int, _ rest: Int = 60) -> PlanItem { PlanItem(ex: ex, sets: s, reps: r, rest: rest) }
    static let templates: [Template] = [
        Template(id: "legs", name: "臀腿", look: "legs", items: [i("squat", 4, 8, 90), i("rdl", 4, 10, 90), i("hipthrust", 4, 10, 90), i("legext", 3, 12), i("bulgarian", 3, 10), i("lunge", 3, 12), i("sumo", 3, 12), i("calf", 4, 15, 45), i("legraise", 3, 12)]),
        Template(id: "push", name: "胸肩三头", look: "push", items: [i("bench", 4, 8, 90), i("dbpress", 4, 10, 90), i("dbbench", 3, 10), i("lateral", 4, 12), i("fly", 3, 12), i("closebench", 3, 10), i("pushdown", 3, 12)]),
        Template(id: "pull", name: "背和二头", look: "pull", items: [i("pullup", 4, 6, 90), i("row", 4, 8, 90), i("pulldown", 3, 10), i("dbrow", 3, 10), i("rearfly", 3, 12), i("bbcurl", 3, 10), i("hammer", 3, 12)])
    ]
    static let week: [String?] = [nil, "pull", "legs", "push", "pull", "legs", "push"]
}
