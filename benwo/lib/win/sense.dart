/// 电脑上认出「现在在看什么」：看前台窗口的程序名和标题，浏览器再看网址。只在这台电脑里判断，不存标题。
library;

/// 认识的软件和网站
class Known {
  final String id, label, cat;
  final List<String> exe; // 程序文件名（小写）
  final List<String> host; // 网站域名
  final List<String> title; // 网页标题里会有的字
  final String url; // 打开它的网址
  const Known(this.id, this.label, this.cat, {this.exe = const [], this.host = const [], this.title = const [], this.url = ''});
}

const knownApps = <Known>[
  Known('douyin', '抖音', 'shortvideo', exe: ['douyin.exe'], host: ['douyin.com'], title: ['- 抖音', '抖音-记录美好生活', '抖音精选'], url: 'https://www.douyin.com'),
  Known('kuaishou', '快手', 'shortvideo', exe: ['kwai.exe', 'kuaishou.exe'], host: ['kuaishou.com', 'gifshow.com'], title: ['快手'], url: 'https://www.kuaishou.com'),
  Known('tiktok', 'TikTok', 'shortvideo', exe: ['tiktok.exe'], host: ['tiktok.com'], title: ['| TikTok', 'TikTok -', 'TikTok']),
  Known('channels', '微信视频号', 'shortvideo', host: ['channels.weixin.qq.com'], title: ['视频号']),
  Known('bili', '哔哩哔哩', 'video', exe: ['哔哩哔哩.exe', 'bilibili.exe'], host: ['bilibili.com', 'b23.tv'], title: ['哔哩哔哩', 'bilibili'], url: 'https://www.bilibili.com'),
  Known('youtube', 'YouTube', 'video', host: ['youtube.com', 'youtu.be'], title: ['- YouTube', 'YouTube'], url: 'https://www.youtube.com'),
  Known('iqiyi', '爱奇艺', 'video', exe: ['qyclient.exe', 'qiyi.exe', 'iqiyi.exe'], host: ['iqiyi.com'], title: ['爱奇艺']),
  Known('qqvideo', '腾讯视频', 'video', exe: ['qqlive.exe'], host: ['v.qq.com'], title: ['腾讯视频']),
  Known('youku', '优酷', 'video', exe: ['youkudesktop.exe', 'youkunplayer.exe'], host: ['youku.com'], title: ['优酷']),
  Known('mgtv', '芒果 TV', 'video', exe: ['mgtv.exe', 'mangotv.exe'], host: ['mgtv.com'], title: ['芒果TV']),
  Known('netflix', 'Netflix', 'video', host: ['netflix.com'], title: ['Netflix']),
  Known('twitch', 'Twitch', 'video', host: ['twitch.tv'], title: ['- Twitch']),
  Known('douyu', '斗鱼直播', 'video', exe: ['douyulive.exe', 'dypclient.exe'], host: ['douyu.com'], title: ['斗鱼']),
  Known('huya', '虎牙直播', 'video', exe: ['huyaclient.exe'], host: ['huya.com'], title: ['虎牙']),
  Known('xhs', '小红书', 'feed', exe: ['xiaohongshu.exe'], host: ['xiaohongshu.com'], title: ['- 小红书', '小红书 -', '小红书'], url: 'https://www.xiaohongshu.com'),
  Known('weibo', '微博', 'feed', host: ['weibo.com', 'weibo.cn'], title: ['微博'], url: 'https://weibo.com'),
  Known('zhihu', '知乎', 'feed', host: ['zhihu.com'], title: ['- 知乎'], url: 'https://www.zhihu.com'),
  Known('tieba', '百度贴吧', 'feed', host: ['tieba.baidu.com'], title: ['百度贴吧']),
  Known('toutiao', '今日头条', 'feed', exe: ['toutiao.exe'], host: ['toutiao.com', 'ixigua.com'], title: ['今日头条', '西瓜视频']),
  Known('douban', '豆瓣', 'feed', host: ['douban.com'], title: ['豆瓣']),
  Known('hupu', '虎扑', 'feed', host: ['hupu.com'], title: ['虎扑']),
  Known('nga', 'NGA', 'feed', host: ['nga.cn', 'ngabbs.com', 'nga.178.com'], title: ['NGA玩家社区']),
  Known('x', 'X（推特）', 'feed', host: ['x.com', 'twitter.com'], title: ['/ X'], url: 'https://x.com'),
  Known('instagram', 'Instagram', 'feed', host: ['instagram.com'], title: ['Instagram']),
  Known('reddit', 'Reddit', 'feed', host: ['reddit.com'], title: ['Reddit']),
  Known('facebook', 'Facebook', 'feed', host: ['facebook.com'], title: ['Facebook']),
  Known('threads', 'Threads', 'feed', host: ['threads.net', 'threads.com'], title: ['Threads']),
  Known('pixiv', 'pixiv', 'feed', host: ['pixiv.net'], title: ['pixiv']),
  Known('fanqie', '番茄小说', 'feed', exe: ['番茄小说.exe'], host: ['fanqienovel.com'], title: ['番茄小说']),
  Known('qidian', '起点中文网', 'feed', host: ['qidian.com'], title: ['起点中文网']),
  // 游戏
  Known('lol', '英雄联盟', 'game', exe: ['league of legends.exe', 'leagueclientux.exe', 'leagueclient.exe']),
  Known('valorant', '无畏契约', 'game', exe: ['valorant-win64-shipping.exe', 'valorant.exe']),
  Known('genshin', '原神', 'game', exe: ['yuanshen.exe', 'genshinimpact.exe']),
  Known('starrail', '崩坏：星穹铁道', 'game', exe: ['starrail.exe']),
  Known('zzz', '绝区零', 'game', exe: ['zenlesszonezero.exe']),
  Known('wuwa', '鸣潮', 'game', exe: ['client-win64-shipping.exe', 'wuthering waves.exe']),
  Known('naraka', '永劫无间', 'game', exe: ['narakabladepoint.exe']),
  Known('delta', '三角洲行动', 'game', exe: ['deltaforceclient-win64-shipping.exe', 'delta_force_launcher.exe']),
  Known('cs2', 'CS2', 'game', exe: ['cs2.exe', 'csgo.exe']),
  Known('dota2', 'Dota 2', 'game', exe: ['dota2.exe']),
  Known('pubg', 'PUBG', 'game', exe: ['tslgame.exe']),
  Known('apex', 'Apex 英雄', 'game', exe: ['r5apex.exe', 'r5apex_dx12.exe']),
  Known('ow', '守望先锋', 'game', exe: ['overwatch.exe']),
  Known('wow', '魔兽世界', 'game', exe: ['wow.exe', 'wowclassic.exe']),
  Known('hearth', '炉石传说', 'game', exe: ['hearthstone.exe']),
  Known('minecraft', '我的世界', 'game', exe: ['minecraft.windows.exe', 'minecraftlauncher.exe'], title: ['Minecraft']),
  Known('roblox', 'Roblox', 'game', exe: ['robloxplayerbeta.exe']),
  Known('crossfire', '穿越火线', 'game', exe: ['crossfire.exe']),
  Known('dnf', '地下城与勇士', 'game', exe: ['dnf.exe']),
  Known('steam', 'Steam', 'game', exe: ['steam.exe', 'steamwebhelper.exe'], host: ['store.steampowered.com', 'steamcommunity.com']),
  Known('wegame', 'WeGame', 'game', exe: ['wegame.exe']),
  Known('epic', 'Epic 游戏', 'game', exe: ['epicgameslauncher.exe']),
  Known('h4399', '4399 小游戏', 'game', host: ['4399.com', '7k7k.com'], title: ['4399', '7k7k']),
  // 购物、新闻：平时不算，过了睡觉时间才算
  Known('taobao', '淘宝', 'shopping', host: ['taobao.com', 'tmall.com'], title: ['淘宝', '天猫']),
  Known('jd', '京东', 'shopping', host: ['jd.com'], title: ['京东']),
  Known('pdd', '拼多多', 'shopping', host: ['pinduoduo.com', 'yangkeduo.com'], title: ['拼多多']),
  Known('xianyu', '闲鱼', 'shopping', host: ['goofish.com'], title: ['闲鱼']),
  Known('qqnews', '腾讯新闻', 'news', host: ['news.qq.com'], title: ['腾讯新闻', '腾讯网']),
  Known('sina', '新浪新闻', 'news', host: ['news.sina.com.cn', 'sina.com.cn'], title: ['新浪']),
  Known('163', '网易新闻', 'news', host: ['news.163.com', 'www.163.com', '3g.163.com', 'c.m.163.com'], title: ['网易新闻', '手机网易网', '网易首页']),
  // 学习、阅读、聊天、工具：从来不拦
  Known('163edu', '网易公开课', 'study', host: ['open.163.com', 'study.163.com'], title: ['网易公开课', '网易云课堂']),
  Known('rain', '雨课堂', 'study', host: ['yuketang.cn'], title: ['雨课堂']),
  Known('chaoxing', '学习通', 'study', host: ['chaoxing.com', 'xuexitong.com'], title: ['学习通', '超星']),
  Known('mooc', '中国大学 MOOC', 'study', host: ['icourse163.org', 'icourses.cn'], title: ['中国大学MOOC', 'MOOC']),
  Known('xuetang', '学堂在线', 'study', host: ['xuetangx.com'], title: ['学堂在线']),
  Known('zhihuishu', '智慧树', 'study', host: ['zhihuishu.com'], title: ['智慧树']),
  Known('cnki', '知网', 'study', host: ['cnki.net', 'wanfangdata.com.cn'], title: ['中国知网']),
  Known('anki', 'Anki', 'study', exe: ['anki.exe']),
  Known('eudic', '欧路词典', 'study', exe: ['eudic.exe', 'youdaodict.exe']),
  Known('coursera', 'Coursera', 'study', host: ['coursera.org', 'edx.org', 'khanacademy.org'], title: ['Coursera', 'Khan Academy']),
  Known('weread', '微信读书', 'reading', host: ['weread.qq.com'], title: ['微信读书']),
  Known('kindle', 'Kindle', 'reading', exe: ['kindle.exe'], host: ['read.amazon.com']),
  Known('pdf', 'PDF', 'reading', exe: ['acrobat.exe', 'acrord32.exe', 'foxitpdfreader.exe', 'foxitreader.exe', 'sumatrapdf.exe']),
  Known('wechat', '微信', 'chat', exe: ['wechat.exe', 'weixin.exe', 'wechatappex.exe']),
  Known('qq', 'QQ', 'chat', exe: ['qq.exe', 'tim.exe']),
  Known('discord', 'Discord', 'chat', exe: ['discord.exe']),
  Known('telegram', 'Telegram', 'chat', exe: ['telegram.exe']),
  Known('dingtalk', '钉钉', 'chat', exe: ['dingtalk.exe', 'feishu.exe', 'lark.exe', 'wxwork.exe']),
  Known('office', '文档和表格', 'tool', exe: ['winword.exe', 'excel.exe', 'powerpnt.exe', 'wps.exe', 'et.exe', 'wpp.exe', 'onenote.exe', 'notion.exe', 'obsidian.exe', 'notepad.exe', 'typora.exe']),
  Known('code', '写代码', 'tool', exe: ['code.exe', 'cursor.exe', 'devenv.exe', 'idea64.exe', 'pycharm64.exe', 'studio64.exe', 'windowsterminal.exe', 'matlab.exe']),
  Known('edit', '剪辑和修图', 'tool', exe: ['jianyingpro.exe', 'capcut.exe', 'adobe premiere pro.exe', 'afterfx.exe', 'photoshop.exe', 'resolve.exe', 'blender.exe', 'lightroom.exe']),
  Known('ai', 'AI 助手', 'tool', exe: ['claude.exe', 'chatgpt.exe', 'doubao.exe'], host: ['claude.ai', 'chatgpt.com', 'kimi.com', 'doubao.com', 'deepseek.com', 'chat.deepseek.com'], title: ['Claude', 'ChatGPT', 'DeepSeek', 'Kimi', '豆包']),
];

Known? knownOf(String id) {
  for (final k in knownApps) {
    if (k.id == id) return k;
  }
  return null;
}

const browsers = {
  'chrome.exe', 'msedge.exe', 'firefox.exe', 'brave.exe', 'opera.exe', 'vivaldi.exe', '360se.exe', '360chrome.exe', '360chromex.exe', 'qqbrowser.exe', 'sogouexplorer.exe',
  '2345explorer.exe', 'quark.exe', 'liebao.exe', 'arc.exe', 'chromium.exe', 'iexplore.exe', 'ucbrowser.exe', 'thorium.exe', 'maxthon.exe', 'zen.exe', 'twinkstar.exe', //
};

/// 系统自己的窗口：桌面、任务栏、锁屏、搜索。不算切换
const systemExe = {'explorer.exe', 'searchhost.exe', 'shellexperiencehost.exe', 'startmenuexperiencehost.exe', 'lockapp.exe', 'textinputhost.exe', 'applicationframehost.exe', 'taskmgr.exe', 'systemsettings.exe'};

const _adultStrong = ['pornhub', 'xvideos', 'xhamster', 'xnxx', 'onlyfans', 'hentai', '黄片', '成人视频', '成人影片', 'missav', 'javdb', 'javbus', 'spankbang', 'redtube', 'youporn', 'eporner'];
const _adultWeak = ['色情', '18禁', '无码', '福利姬', 'nsfw', 'porn', '成人内容', '约炮', '中文字幕 av', 'av在线'];
const _study = [
  '学习', '课程', '教程', '讲解', '复习', '考试', '单词', '英语', '数学', '物理', '化学', '编程', '论文', '笔记', '网课', '知识点', '讲座', '习题', '考研', '四级', '六级', '高数', '线代', '微积分', '定理', '公式', '作业', '期末', '公开课', '第一讲', '章节', //
  '代数', '概率论', '力学', '电路', '离散数学', '数据结构', '马原', '毛概', '近代史', '军事理论', '形势与政策', '导论', '期中', '真题', '精讲', '专升本', '计算机二级', '课件', 'c语言', 'python', '入门到精通', '零基础', '从零开始', '实验课', '雅思', '托福', '执照', '理论考', 'lecture', 'tutorial', 'course', 'vocabulary', 'grammar', 'lesson',
];
const _fun = ['搞笑', '鬼畜', '直播', '抽奖', '八卦', '吃瓜', '综艺', '短剧', '整活', '名场面', '颜值', '热搜', '爆笑', '沙雕', '游戏实况', '变装', '舞蹈', '盘点'];

/// 文档、搜索、邮箱的页面：标题开头常带网站名（「快手分析报告 - 腾讯文档」），不能凭标题认，看网址
const _notByTitle = ['.doc', '.ppt', '.xls', '.pdf', '腾讯文档', '金山文档', '石墨文档', '飞书云文档', 'google 文档', 'google docs', '百度搜索', 'google 搜索', 'google search', '- 搜索', '- bing', '邮箱'];

class Seen {
  final String app, label, cat;

  /// 浏览器里认不出是哪个网站：要再看一眼网址
  final bool ask;
  const Seen(this.app, this.label, this.cat, {this.ask = false});
  static const none = Seen('', '', 'other');
}

int _hits(String low, List<String> l) => l.where(low.contains).length;

/// 标题里有没有学习的字。笔记本电脑、抄作业不算
bool _learn(String low) => _hits(low.replaceAll(RegExp('笔记本(?![里上中])|抄作业|of course'), ''), _study) >= 1;

String exeName(String path) => path.split(RegExp(r'[\\/]')).last.toLowerCase();

/// 去掉浏览器自己加的尾巴：「… - Google Chrome」「… 和另外 3 个页面 - 个人 - Microsoft Edge」。
/// 用户配置的名字可以是任何字，所以给两种切法：去掉它、留着它
List<String> pageTitles(String title) {
  String more(String t) => t.replaceFirst(RegExp(r'( ?和另外 ?\d+ ?个(页面|标签页).*| and \d+ more (page|tab)s?.*)$'), '').trim();
  final t = title.replaceAll(RegExp('[\u200b\u200e\u200f]'), '');
  final m = RegExp(r' [-—–] ?(Google Chrome|Microsoft ?Edge|Mozilla Firefox|Firefox|Brave|Opera|Vivaldi|360[^-]*浏览器[^-]*|QQ浏览器[^-]*|搜狗[^-]*浏览器[^-]*|夸克[^-]*|Chromium)( ?\(.*\))?( [-—–] .{1,24})?$').firstMatch(t);
  if (m == null) return [more(t)];
  final a = t.substring(0, m.start), i = a.lastIndexOf(RegExp(r' [-—–] '));
  return [more(a), if (i > 0 && a.length - i < 28) more(a.substring(0, i))];
}

String? hostOf(String url) {
  final m = RegExp(r'^(?:[a-z]+://)?([^/?#:]+)', caseSensitive: false).firstMatch(url.trim());
  final h = m?.group(1)?.toLowerCase();
  return h == null || !h.contains('.') ? null : h;
}

bool _under(String host, String domain) => host == domain || host.endsWith('.$domain');

/// [exe] 完整路径，[title] 窗口标题，[url] 浏览器地址栏（没有就空着），[extra] 用户自己加的程序：文件名 → 显示的名字
///
/// [desc] 程序自己登记的名字。不认识的软件用它或文件名称呼，窗口标题只用来判断，不留下来
Seen judge(String exe, String title, {String url = '', String desc = '', Map<String, String> extra = const {}}) {
  final name = exeName(exe), low = '$title $url'.toLowerCase(), path = exe.toLowerCase();
  final web = browsers.contains(name);
  // 「饭店里番茄炒蛋」不是「里番」
  final adult = _adultStrong.any(low.contains) || RegExp('里番(?![茄外])').hasMatch(low) || _hits(low, _adultWeak) >= 2;
  if (adult && web) return const Seen('adult', '成人内容', 'adult');
  if (!web) {
    for (final k in knownApps) {
      if (k.exe.contains(name)) return _fix(k, title);
    }
    if (name == 'javaw.exe' && title.contains('Minecraft')) return _fix(knownOf('minecraft')!, title);
    if (extra.containsKey(name)) return Seen('exe:$name', extra[name]!, 'other');
    // 装在游戏平台文件夹里的，按游戏算
    if (!path.contains(r'\wallpaper_engine\') && (path.contains(r'\steamapps\common\') || path.contains(r'\wegameapps\') || path.contains(r'\epic games\') && !path.contains('launcher') || path.contains(r'\riot games\') || path.contains(r'\mihoyo'))) {
      return Seen('exe:$name', _nice(desc, name), 'game');
    }
    if (systemExe.contains(name) || name.isEmpty) return Seen.none;
    return Seen('exe:$name', _nice(desc, name), 'other');
  }
  final h = url.isEmpty ? null : hostOf(url);
  // 发自己作品的后台是在做事，不算刷
  if (h != null && const ['creator.douyin.com', 'member.bilibili.com', 'creator.xiaohongshu.com', 'studio.youtube.com'].any((d) => _under(h, d)) || h == null && RegExp('^(创作中心|抖音创作者中心|小红书创作服务平台|创作者服务平台)').hasMatch(title.trim())) {
    return const Seen('web', '浏览器', 'tool');
  }
  if (h != null) {
    Known? best;
    for (final k in knownApps) {
      for (final d in k.host) {
        if (_under(h, d) && (best == null || d.length > best.host.first.length)) best = k;
      }
    }
    if (best != null) return _fix(best, title);
    return Seen('web', '浏览器', _learn(low) && _hits(low, _fun) == 0 ? 'study' : 'other');
  }
  for (final t in _notByTitle.any(low.contains) ? const <String>[] : pageTitles(title)) {
    for (final k in knownApps) {
      if (k.title.any((x) => _tail(t, x))) return _fix(k, title);
    }
  }
  return Seen('web', '浏览器', 'other', ask: true);
}

/// 网站名多半在标题最后，或者整个标题就是它；中间提到不算（比如「怎么卸载抖音 - 搜索」）
bool _tail(String t, String x) {
  final a = t.toLowerCase(), b = x.toLowerCase();
  return a.endsWith(b) || a.startsWith(b) && (a.length < b.length + 26);
}

String _nice(String desc, String exe) {
  final d = desc.trim();
  return d.isNotEmpty && d.length <= 24 ? d : exe.replaceAll(RegExp(r'\.exe$'), '');
}

/// 看标题认「真的在学」，和安卓 Learn.kt 是同一套。说「是」基本可信；说「不是」只代表不知道
final _how = RegExp('教程|教学|公开课|网课|讲座|课件|复习|lecture|tutorial|lesson|(?<!of )course|讲解|详解|详细解析|精讲|串讲|精听|知识点|真题|例题|习题|选择题|题型|道题|大题|考题|考点|公式|定理|定义|证明|课程|入门|从入门到精通|速通|速成|零基础|0基础|自学|笔记|整理|整合|总结|分析|归纳|第 ?[0-9一二三四五六七八九十]+ ?[讲课章步节]|语法|用法|词汇|单词|听力|发音|原理|实验|怎么设置|怎么加|怎么用|如何理解|如何转|什么是|什么用|搞懂|学会|保姆级|高等数学|高数|线性代数|从句|笔顺|演示|报错|时间轴|特征值|的极限|变换|经典拍摄|运镜|到底怎么用|怎么使用|使用方法|使用方式|使用技巧|讲义|总复习|点位|叫做|知识|要领|步骤');
final _about = RegExp('上岸|逆袭|学霸|学渣|学习法|学习方法|经验|自律|日常|日记|vlog|一天|女大|心态|期末周|考试周|熬夜|通宵|破防|现状|氛围|结局|搞笑|笑死|笑场|名场面|瞬间|恶搞|模仿|表情包|有什么用|没用|没有用|无用|意义|后悔|开箱|好物|测评|推荐十|集锦|整活|短剧|大结局|情侣|夫妻|(?<![a-z])cp(?![a-z])|直播|八卦|吃瓜|综艺|颜值|热搜|明星|强度|斗志|计专|秘籍|诀窍|配件|晒单|书桌|生存指南|笑不活|指南|千万别学|片段|反应|未完待续|努力|建议|过来人|规划|高效|如何看待|你会给|走完|工资|月薪|演唱会|治愈|萌宠|段子|笑|狂赚|老师的|数学老师|程序员|大学生|女生|男生|熬|的那些|太难了|王者荣耀|推荐|探店|美食|混剪|分手|网红|天坑|就业');
bool isStudyTitle(String title) {
  final low = title.toLowerCase().replaceAll(RegExp('笔记本(?![里上中])|抄作业'), '');
  int kinds(RegExp r) => r.allMatches(low).map((m) => m[0]).toSet().length;
  final h = kinds(_how), a = kinds(_about);
  return (h >= 1 && a == 0) || (h >= 3 && a <= 1) || (h >= 5 && a <= 2);
}

/// 视频网站上看课：算学习
Seen _fix(Known k, String title) {
  if (k.cat == 'video' || k.cat == 'feed' || k.cat == 'shortvideo') {
    if (isStudyTitle(title)) return Seen(k.id, k.label, 'study');
  }
  return Seen(k.id, k.label, k.cat);
}
