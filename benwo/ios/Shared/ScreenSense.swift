import Foundation

// 看懂屏幕：输入是一屏上认出来的文字（带位置），输出是「在哪个 App、哪一类、大概什么内容」。
// 只处理文字，不碰图片；这个文件不依赖苹果的识字和录屏接口，可以单独测试。

/// 屏幕上的一行字。x、y 是左上角，都换算成 0 到 1，y 从上往下
struct TextLine {
  var s: String
  var x: Double, y: Double, w: Double, h: Double
  var midY: Double { y + h / 2 }
}

/// 认识的 App。top / bottom 是它顶上、底下那一排固定的字；any 是别的特征
struct KnownApp {
  let id: String, label: String, cat: String, scheme: String
  var bundle: [String] = []
  var top: [String] = []
  var bottom: [String] = []
  var any: [String] = []
}

enum Catalog {
  static let apps: [KnownApp] = [
    KnownApp(id: "douyin", label: "抖音", cat: "shortvideo", scheme: "snssdk1128://", bundle: ["com.ss.iphone.ugc.Aweme"],
             top: ["推荐", "关注", "精选", "团购", "同城", "经验", "热点", "直播", "商城"], bottom: ["首页", "朋友", "商城", "消息", "我"], any: ["抖音", "相关搜索", "作者声明", "拍同款", "听抖音"]),
    KnownApp(id: "kuaishou", label: "快手", cat: "shortvideo", scheme: "kwai://", bundle: ["com.jiangjia.gif", "com.kuaishou.nebula"],
             top: ["关注", "发现", "同城", "精选"], bottom: ["首页", "精选", "消息", "我", "去赚钱"], any: ["快手", "老铁", "作品等级"]),
    KnownApp(id: "xhs", label: "小红书", cat: "feed", scheme: "xhsdiscover://", bundle: ["com.xingin.discover"],
             top: ["关注", "发现", "附近", "同城"], bottom: ["首页", "市集", "购物", "视频", "热门", "消息", "我"], any: ["小红书", "说点什么", "大家都在搜", "薯"]),
    KnownApp(id: "bili", label: "哔哩哔哩", cat: "video", scheme: "bilibili://", bundle: ["tv.danmaku.bilianime"],
             top: ["直播", "推荐", "热门", "动画", "追番", "影视", "简介", "评论"], bottom: ["首页", "动态", "会员购", "我的"], any: ["哔哩哔哩", "bilibili", "发个友善的弹幕", "点我发弹幕", "稍后再看", "投币", "充电", "UP主"]),
    KnownApp(id: "weibo", label: "微博", cat: "feed", scheme: "sinaweibo://", bundle: ["com.sina.weibo"],
             top: ["关注", "推荐", "同城"], bottom: ["微博", "视频", "超话", "发现", "消息", "我"], any: ["微博", "热搜", "来自微博", "超话"]),
    KnownApp(id: "zhihu", label: "知乎", cat: "feed", scheme: "zhihu://", bundle: ["com.zhihu.ios"],
             top: ["关注", "推荐", "热榜", "想法"], bottom: ["首页", "关注", "会员", "消息", "我的", "未登录"], any: ["知乎", "赞同", "写回答", "个回答", "盐选"]),
    KnownApp(id: "tieba", label: "百度贴吧", cat: "feed", scheme: "com.baidu.tieba://", top: ["关注", "推荐", "热榜"], bottom: ["首页", "进吧", "消息", "我的"], any: ["贴吧", "吧友", "楼主"]),
    KnownApp(id: "toutiao", label: "今日头条", cat: "feed", scheme: "snssdk141://", top: ["关注", "推荐", "热榜", "小说"], bottom: ["首页", "视频", "任务", "我的"], any: ["今日头条", "头条"]),
    KnownApp(id: "tencentvideo", label: "腾讯视频", cat: "video", scheme: "tenvideo://", top: ["精选", "电视剧", "电影", "综艺", "动漫"], bottom: ["首页", "短剧", "会员", "草场地", "我的"], any: ["腾讯视频"]),
    KnownApp(id: "iqiyi", label: "爱奇艺", cat: "video", scheme: "iqiyi://", top: ["推荐", "电视剧", "电影", "综艺", "短剧"], bottom: ["首页", "随刻", "会员", "消息", "我的"], any: ["爱奇艺"]),
    KnownApp(id: "youtube", label: "YouTube", cat: "video", scheme: "youtube://", bundle: ["com.google.ios.youtube"], top: ["All", "全部"], bottom: ["Home", "Shorts", "Subscriptions", "You", "首页", "订阅内容", "我"], any: ["YouTube", "Shorts", "订阅者"]),
    KnownApp(id: "x", label: "X（推特）", cat: "feed", scheme: "twitter://", bundle: ["com.atebits.Tweetie2"], top: ["For you", "Following", "为你推荐", "正在关注", "为你"], bottom: [], any: ["Repost", "转帖", "引用帖子"]),
    KnownApp(id: "instagram", label: "Instagram", cat: "feed", scheme: "instagram://", bundle: ["com.burbn.instagram"], top: ["Instagram", "For you", "Reels"], bottom: [], any: ["Instagram", "Reels", "Suggested for you"]),
    KnownApp(id: "tiktok", label: "TikTok", cat: "shortvideo", scheme: "snssdk1233://", bundle: ["com.zhiliaoapp.musically"], top: ["Following", "For You", "LIVE", "Explore"], bottom: ["Home", "Friends", "Inbox", "Profile", "Shop"], any: ["TikTok"]),
    KnownApp(id: "wzry", label: "王者荣耀", cat: "game", scheme: "tencent1104466820://", any: ["王者荣耀", "召回中", "发起进攻", "撤退", "请求集合", "击败", "补刀", "对战匹配"]),
    KnownApp(id: "hpjy", label: "和平精英", cat: "game", scheme: "", any: ["和平精英", "剩余人数", "跳伞", "空投", "安全区"]),
    // 微信：聊天只记「聊天」；视频号单独算短视频
    KnownApp(id: "channels", label: "微信视频号", cat: "shortvideo", scheme: "weixin://", top: ["关注", "朋友", "推荐", "直播"], bottom: [], any: ["视频号", "朋友推荐", "位朋友赞过", "个朋友看过"]),
    KnownApp(id: "wechat", label: "微信", cat: "chat", scheme: "weixin://", bundle: ["com.tencent.xin"], bottom: ["微信", "通讯录", "发现", "我"], any: ["朋友圈", "按住说话", "按住 说话", "对方正在输入", "通讯录"]),
    KnownApp(id: "qq", label: "QQ", cat: "chat", scheme: "mqq://", bundle: ["com.tencent.mqq"], bottom: ["消息", "频道", "小世界", "联系人", "动态"], any: ["QQ空间", "联系人", "频道"]),
    KnownApp(id: "telegram", label: "Telegram", cat: "chat", scheme: "tg://", bundle: ["ph.telegra.Telegraph"], bottom: ["Contacts", "Calls", "Chats", "Settings", "联系人", "通话", "对话", "设置"], any: ["Telegram"]),
    KnownApp(id: "taobao", label: "淘宝", cat: "shopping", scheme: "taobao://", bundle: ["com.taobao.taobao4iphone"], top: ["推荐", "关注", "闪购"], bottom: ["首页", "视频", "逛逛", "消息", "购物车", "我的淘宝"], any: ["我的淘宝", "淘宝", "加入购物车", "天猫"]),
    KnownApp(id: "pdd", label: "拼多多", cat: "shopping", scheme: "pinduoduo://", bottom: ["首页", "多多视频", "大促会场", "聊天", "个人中心"], any: ["拼多多", "多多视频", "百亿补贴", "个人中心", "发起拼单"]),
    KnownApp(id: "jd", label: "京东", cat: "shopping", scheme: "openapp.jdmobile://", bottom: ["首页", "新品", "逛", "外卖", "购物车", "我的"], any: ["京东", "京豆", "加入购物车"]),
    KnownApp(id: "xianyu", label: "闲鱼", cat: "shopping", scheme: "fleamarket://", top: ["关注", "推荐", "附近"], bottom: ["闲鱼", "会玩", "卖闲置", "消息", "我的"], any: ["闲鱼", "卖闲置", "我想要"]),
    KnownApp(id: "chaoxing", label: "学习通", cat: "study", scheme: "", bottom: ["首页", "消息", "笔记", "小组", "我"], any: ["学习通", "超星", "章节", "任务点", "随堂练习"]),
    KnownApp(id: "duolingo", label: "多邻国", cat: "study", scheme: "duolingo://", bundle: ["com.duolingo.DuolingoMobile"], any: ["多邻国", "Duolingo", "连胜", "检查答案"]),
    KnownApp(id: "baicizhan", label: "百词斩", cat: "study", scheme: "baicizhan://", any: ["百词斩", "背单词", "今日新词", "开始背"]),
    KnownApp(id: "weread", label: "微信读书", cat: "reading", scheme: "weread://", bundle: ["com.tencent.weread"], bottom: ["发现", "书架", "阅读", "我"], any: ["微信读书", "书架", "想法", "字数"]),
    KnownApp(id: "claude", label: "Claude", cat: "tool", scheme: "claude://", any: ["Claude", "Reply to Claude", "回复 Claude"]),
  ]
  static func app(_ id: String) -> KnownApp? { apps.first { $0.id == id } }
  static func byBundle(_ b: String) -> KnownApp? { apps.first { $0.bundle.contains(b) } }
}

/// 看一屏得到的结果
struct Seen: Equatable {
  var app = ""        // Catalog 里的 id；认不出是空的
  var label = ""
  var cat = "other"
  var topic = ""      // 内容大概是什么：学习 / 搞笑 / 游戏……
  var title = ""      // 留下来的一句话，已经去掉号码；聊天、付款、密码页永远是空的
  var skipped = false // 付款、密码、验证码这类页面：什么都不记
  var home = false    // 回到桌面
  var own = false     // 本我自己的页面
}

enum Reader {
  static let scrollCats: Set<String> = ["shortvideo", "feed", "video", "game"]
  static let nightCats: Set<String> = ["shopping", "news"]
  static let catNames = ["study": "学习", "reading": "阅读", "chat": "聊天", "tool": "工具", "news": "新闻", "shortvideo": "短视频", "feed": "信息流",
                         "video": "长视频", "game": "游戏", "shopping": "购物", "adult": "成人内容", "other": "其他"]

  /// 出现一个就整页不记
  static let secretStrong = ["支付密码", "输入密码", "登录密码", "请输入验证码", "短信验证码", "银行卡号", "身份证号", "确认付款", "确认支付", "立即支付", "收银台", "付款码", "收付款",
                             "转账金额", "可用余额", "账户余额", "交易明细", "数字人民币", "安全键盘", "面容支付", "Enter Password", "Passcode", "CVV", "指纹支付"]
  /// 出现两个才算
  static let secretWeak = ["密码", "验证码", "转账", "余额", "付款", "银行", "信用卡", "支付宝", "Apple Pay", "账单", "理财", "password", "身份证", "收款"]

  static let adultStrong = ["pornhub", "xvideos", "xhamster", "xnxx", "onlyfans", "hentai", "黄片", "成人视频", "成人影片", "里番"]
  static let adultWeak = ["色情", "18禁", "无码", "福利姬", "nsfw", "porn", "成人内容", "约炮"]

  static let topics: [(String, [String])] = [
    ("学习", ["学习", "课程", "教程", "讲解", "复习", "考试", "单词", "英语", "数学", "物理", "化学", "编程", "论文", "笔记", "网课", "知识点", "讲座", "习题", "考研", "四级", "六级", "高数", "线代", "微积分", "定理", "公式", "作业", "期末", "公开课", "第一讲", "章节", "c语言", "lecture", "tutorial", "course", "vocabulary", "grammar"]),
    ("搞笑", ["搞笑", "鬼畜", "整活", "爆笑", "沙雕", "笑死", "哈哈哈", "段子", "名场面"]),
    ("八卦娱乐", ["八卦", "吃瓜", "综艺", "明星", "塌房", "绯闻", "粉丝", "热搜", "短剧"]),
    ("游戏", ["游戏", "王者", "原神", "吃鸡", "上分", "开黑", "排位", "电竞", "皮肤", "steam"]),
    ("颜值", ["颜值", "小姐姐", "变装", "热舞", "身材", "美女", "帅哥"]),
    ("美食", ["美食", "探店", "好吃", "食谱", "做法", "火锅", "外卖", "奶茶"]),
    ("运动健身", ["健身", "跑步", "减脂", "增肌", "训练", "篮球", "足球", "马拉松", "瑜伽"]),
    ("航拍影视", ["航拍", "无人机", "大疆", "剪辑", "运镜", "摄影", "调色"]),
    ("科技", ["ai", "人工智能", "大模型", "芯片", "手机评测", "数码", "科技", "机器人", "chatgpt", "claude"]),
    ("新闻时事", ["新闻", "通报", "外交部", "记者", "警方", "国际", "地震", "发布会"]),
    ("财经", ["股票", "基金", "a股", "经济", "美联储", "投资", "财经"]),
    ("情感", ["恋爱", "分手", "暗恋", "前任", "情感", "emo", "失恋", "对象"]),
    ("购物种草", ["好物", "种草", "平替", "测评", "下单", "优惠券", "到手价", "直播间", "小黄车"]),
    ("旅行", ["旅行", "旅游", "攻略", "景点", "酒店", "自驾", "机票"]),
    ("动漫", ["动漫", "番剧", "二次元", "漫画", "追番", "cos"]),
    ("音乐", ["歌曲", "翻唱", "演唱会", "音乐", "吉他", "bgm"]),
  ]

  /// 界面上固定的字，不算内容
  static let chrome: Set<String> = ["首页", "朋友", "商城", "消息", "我", "推荐", "关注", "精选", "团购", "同城", "热点", "直播", "发现", "附近", "购物", "视频", "热门", "动态", "会员购", "我的", "展开", "收起", "分享", "评论",
                                   "点赞", "收藏", "搜索", "取消", "返回", "更多", "全部", "打开", "下载", "登录", "说点什么", "相关搜索", "写评论", "弹幕", "发送", "作者声明"]

  static func scrolls(_ cat: String, asleep: Bool) -> Bool { scrollCats.contains(cat) || (asleep && nightCats.contains(cat)) }

  private static func count(_ low: String, _ words: [String]) -> Int { words.reduce(0) { $0 + (low.contains($1.lowercased()) ? 1 : 0) } }

  /// 顶上一排、底下一排常常被连成一行认出来，所以既看整行，也看拆开的词
  private static func words(_ l: [TextLine]) -> Set<String> {
    var o = Set<String>()
    for x in l {
      let t = x.s.trimmingCharacters(in: .whitespacesAndNewlines)
      o.insert(t)
      for p in t.split(whereSeparator: { " ·|｜/、•\t".contains($0) }) { o.insert(String(p)) }
    }
    return o
  }

  static func read(_ lines: [TextLine]) -> Seen {
    var out = Seen()
    guard !lines.isEmpty else { return out }
    let all = lines.map(\.s).joined(separator: "\n")
    let low = all.lowercased()
    if secretStrong.contains(where: { low.contains($0.lowercased()) }) || count(low, secretWeak) >= 3 {
      out.skipped = true
      out.label = "不记的页面"
      return out
    }
    if ["安心刷", "三条路", "呼一口气", "我来做事", "换路页"].reduce(0, { $0 + (all.contains($1) ? 1 : 0) }) >= 2 { out.own = true; out.app = "benwo"; out.label = "本我"; out.cat = "tool"; return out }

    let topW = words(lines.filter { $0.midY > 0.03 && $0.midY < 0.15 })
    let botW = words(lines.filter { $0.midY > 0.88 })
    // 桌面：短短的 App 名字散在各处，又没有哪一行是长句子
    let short = lines.filter { $0.s.count <= 6 && $0.midY > 0.08 && $0.midY < 0.9 }
    let names = Set(Catalog.apps.map(\.label) + ["设置", "照片", "相机", "日历", "时钟", "备忘录", "天气", "地图", "App Store", "电话", "信息", "支付宝", "快捷指令", "钱包", "文件", "音乐", "高德地图", "美团"])
    if short.filter({ names.contains($0.s) }).count >= 5 && !lines.contains(where: { $0.s.count > 16 }) { out.home = true; out.label = "桌面"; return out }

    var best: (KnownApp, Double)?
    for a in Catalog.apps {
      var p = 0.0
      let b = a.bottom.filter { botW.contains($0) }.count
      let t = a.top.filter { topW.contains($0) }.count
      let k = a.any.filter { low.contains($0.lowercased()) }.count
      if b >= 2 { p += Double(b) * 1.0 + (Double(b) / Double(max(a.bottom.count, 1))) }
      if t >= 2 { p += Double(t) * 0.8 }
      p += Double(k) * 0.9
      // 底栏里有它独有的字，更可信
      if p >= 1.6, p > (best?.1 ?? 0) { best = (a, p) }
    }
    if let (a, _) = best {
      out.app = a.id
      out.label = a.label
      out.cat = a.cat
    }

    if adultStrong.contains(where: { low.contains($0) }) || count(low, adultWeak) >= 2 {
      out.cat = "adult"
      out.topic = "成人内容"
      return out
    }
    // 聊天只记「聊天」两个字，不看内容
    if out.cat == "chat" { return out }

    var top: (String, Int)?
    for (n, w) in topics {
      let c = count(low, w)
      if c > (top?.1 ?? 0) { top = (n, c) }
    }
    if let (n, c) = top, c >= 1 { out.topic = n; if n == "学习", c >= 2, out.cat == "other" || out.cat == "video" { out.cat = "study" } }
    // 认不出是哪个 App：只留大类和内容标签，不留原文
    if !out.app.isEmpty { out.title = title(lines, cat: out.cat) }
    return out
  }

  /// 从一屏里挑一句最像标题的：短视频看下半截，其他看中间；去掉号码和界面上的字
  static func title(_ lines: [TextLine], cat: String) -> String {
    let zone: ClosedRange<Double> = cat == "shortvideo" ? 0.62...0.93 : 0.12...0.85
    let c = lines.filter { zone.contains($0.midY) && !chrome.contains($0.s) && $0.s.count >= 6 && !$0.s.hasPrefix("@") }
    guard let b = c.max(by: { weight($0) < weight($1) }) else { return "" }
    return clean(b.s)
  }

  private static func weight(_ l: TextLine) -> Double {
    let han = l.s.unicodeScalars.filter { $0.value >= 0x4E00 && $0.value <= 0x9FFF }.count
    let letters = l.s.unicodeScalars.filter { ("a"..."z").contains($0) || ("A"..."Z").contains($0) }.count
    return Double(min(han, 24)) + Double(min(letters, 40)) * 0.3 + l.h * 200
  }

  /// 去掉手机号、卡号、邮箱、网址这些；最多留 40 个字
  static func clean(_ s: String) -> String {
    var t = s
    for (p, r) in [("[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+", "…"), ("https?://\\S+", "…"), ("[0-9][0-9 -]{4,}[0-9Xx]", "…"), ("\\s+", " ")] {
      t = t.replacingOccurrences(of: p, with: r, options: .regularExpression)
    }
    t = t.trimmingCharacters(in: .whitespacesAndNewlines)
    return t.count > 40 ? String(t.prefix(40)) + "…" : t
  }
}

// ======================= 数「划了几下」：只看一张 18×32 的灰度小格子，存不下任何内容 =======================

struct FlipCounter {
  static let cols = 18, rows = 32
  private var prev: [UInt8] = []
  private var prevAt: Double = 0
  private var travel = 0.0
  private var hops = 0               // 连着几张小格子都在往同一边移
  private var travelAt: Double = 0
  private var lastFlip: Double = -10

  /// 放进一格子灰度（一行一行排），返回这一刻是不是刚划完一下
  mutating func feed(_ g: [UInt8], at t: Double) -> Bool {
    defer { prev = g; prevAt = t }
    let c = Self.cols, r = Self.rows
    guard g.count == c * r, prev.count == c * r, t - prevAt < 0.5 else { travel = 0; return false }
    // 中间那一块（避开状态栏、底栏）
    let y0 = 4, y1 = r - 4
    func sad(_ s: Int) -> Double {
      var sum = 0, n = 0
      for y in y0..<y1 {
        let q = y + s
        if q < y0 || q >= y1 { continue }
        for x in 0..<c { sum += abs(Int(g[y * c + x]) - Int(prev[q * c + x])); n += 1 }
      }
      return n == 0 ? 999 : Double(sum) / Double(n)
    }
    let still = sad(0)
    if still < 4 { if t - travelAt > 0.5 { travel = 0 }; return false }
    var bs = 0, bv = still
    for s in 1...16 { for k in [s, -s] { let v = sad(k); if v < bv { bv = v; bs = k } } }
    // 整块平移后对得上，才是在划；画面自己换镜头对不上
    if bs != 0 && bv < still * 0.55 {
      if travel != 0 && (travel > 0) != (bs > 0) { travel = 0 }
      hops = travel == 0 ? 1 : hops + 1
      travel += Double(bs)
      travelAt = t
    } else if t - travelAt > 0.6 { travel = 0 }
    // 只有一张对得上可能是碰巧，连着两张才算
    if abs(travel) >= 8, hops >= 2, t - lastFlip > 0.7 {
      lastFlip = t
      travel = 0
      return true
    }
    return false
  }
}
