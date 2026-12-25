package com.benwo.benwo

import android.view.accessibility.AccessibilityNodeInfo

/**
 * 浏览器里在看哪个网站：只读地址栏，认出来就按那个网站算（名单和电脑版 sense.dart 一致）。
 * 网址只在这一刻用一下，不存、不记日志、不上传；记下来的只有「web:douyin」这样的代号。
 */
object Sites {
    class Site(val id: String, val label: String, val cat: String, val hosts: List<String>)

    private fun s(id: String, label: String, cat: String, vararg hosts: String) = Site("web:$id", label, cat, hosts.toList())

    /** 只收会出手的那几类；购物、新闻过了睡觉时间才算 */
    val ALL = listOf(
        s("douyin", "抖音网页版", "shortvideo", "douyin.com"),
        s("kuaishou", "快手网页版", "shortvideo", "kuaishou.com", "gifshow.com"),
        s("tiktok", "TikTok 网页版", "shortvideo", "tiktok.com"),
        s("channels", "微信视频号", "shortvideo", "channels.weixin.qq.com"),
        s("bili", "哔哩哔哩网页版", "video", "bilibili.com", "b23.tv"),
        s("youtube", "YouTube 网页版", "video", "youtube.com", "youtu.be"),
        s("iqiyi", "爱奇艺网页版", "video", "iqiyi.com"),
        s("qqvideo", "腾讯视频网页版", "video", "v.qq.com"),
        s("youku", "优酷网页版", "video", "youku.com"),
        s("mgtv", "芒果 TV 网页版", "video", "mgtv.com"),
        s("netflix", "Netflix 网页版", "video", "netflix.com"),
        s("twitch", "Twitch 网页版", "video", "twitch.tv"),
        s("douyu", "斗鱼网页版", "video", "douyu.com"),
        s("huya", "虎牙网页版", "video", "huya.com"),
        s("xhs", "小红书网页版", "feed", "xiaohongshu.com"),
        s("weibo", "微博网页版", "feed", "weibo.com", "weibo.cn"),
        s("zhihu", "知乎网页版", "feed", "zhihu.com"),
        s("tieba", "百度贴吧", "feed", "tieba.baidu.com"),
        s("toutiao", "今日头条网页版", "feed", "toutiao.com", "ixigua.com"),
        s("douban", "豆瓣网页版", "feed", "douban.com"),
        s("hupu", "虎扑网页版", "feed", "hupu.com"),
        s("nga", "NGA", "feed", "nga.cn", "ngabbs.com", "nga.178.com"),
        s("x", "X（推特）网页版", "feed", "x.com", "twitter.com"),
        s("instagram", "Instagram 网页版", "feed", "instagram.com"),
        s("reddit", "Reddit 网页版", "feed", "reddit.com"),
        s("facebook", "Facebook 网页版", "feed", "facebook.com"),
        s("threads", "Threads 网页版", "feed", "threads.net", "threads.com"),
        s("pixiv", "pixiv 网页版", "feed", "pixiv.net"),
        s("fanqie", "番茄小说网页版", "feed", "fanqienovel.com"),
        s("qidian", "起点中文网", "feed", "qidian.com"),
        s("steam", "Steam 网页版", "game", "store.steampowered.com", "steamcommunity.com"),
        s("h4399", "4399 小游戏", "game", "4399.com", "7k7k.com"),
        s("taobao", "淘宝网页版", "shopping", "taobao.com", "tmall.com"),
        s("jd", "京东网页版", "shopping", "jd.com"),
        s("pdd", "拼多多网页版", "shopping", "pinduoduo.com", "yangkeduo.com"),
        s("xianyu", "闲鱼网页版", "shopping", "goofish.com"),
        s("qqnews", "腾讯新闻网页版", "news", "news.qq.com"),
        s("sina", "新浪新闻网页版", "news", "sina.com.cn"),
        s("163", "网易新闻网页版", "news", "163.com"),
    )

    private val byId = ALL.associateBy { it.id }
    fun of(id: String): Site? = byId[id]

    private val address = Regex("^(?:https?://)?([a-z0-9-]+(?:\\.[a-z0-9-]+)+)(?::\\d+)?(?:[/?#].*)?$", RegexOption.IGNORE_CASE)

    /** 地址栏里的字是哪个网站；不是认识的网站（搜索词、空白页、别的网址）返回 null */
    fun match(text: String): Site? {
        val host = address.find(text.trim())?.groupValues?.get(1)?.lowercase() ?: return null
        var best: Site? = null
        var len = 0
        for (s in ALL) for (d in s.hosts) if ((host == d || host.endsWith(".$d")) && d.length > len) { best = s; len = d.length }
        return best
    }

    /** 常见浏览器地址栏的控件名 */
    private val bars = listOf("url_bar", "mozac_browser_toolbar_url_view", "location_bar_edit_text", "url", "address_bar", "url_field")
    private val barName = Regex("url|address|location|omnibox", RegexOption.IGNORE_CASE)

    /** 地址栏现在写着什么。null = 看不到（收起来了、不认识这个浏览器、正在打字） */
    fun bar(root: AccessibilityNodeInfo, pkg: String): String? {
        fun read(n: AccessibilityNodeInfo) = if (n.isFocused) null else (n.text ?: n.contentDescription)?.toString()?.takeIf { it.isNotBlank() }
        for (id in bars) for (n in root.findAccessibilityNodeInfosByViewId("$pkg:id/$id")) read(n)?.let { return it }
        // 别的浏览器：找自己的控件里名字像地址栏的。网页里的东西没有「包名:id/」开头
        val queue = ArrayDeque<AccessibilityNodeInfo>()
        queue.add(root)
        var seen = 0
        while (queue.isNotEmpty() && seen++ < 200) {
            val n = queue.removeFirst()
            val name = n.viewIdResourceName
            if (name != null && name.startsWith("$pkg:id/") && barName.containsMatchIn(name.substringAfter('/'))) read(n)?.let { return it }
            for (i in 0 until n.childCount) n.getChild(i)?.let { queue.add(it) }
        }
        return null
    }

    /** 网页的标题（有的浏览器给得出来），用来认网课 */
    fun title(root: AccessibilityNodeInfo): String {
        val queue = ArrayDeque<AccessibilityNodeInfo>()
        queue.add(root)
        var seen = 0
        while (queue.isNotEmpty() && seen++ < 200) {
            val n = queue.removeFirst()
            if (n.className?.toString() == "android.webkit.WebView") return n.text?.toString() ?: ""
            for (i in 0 until n.childCount) n.getChild(i)?.let { queue.add(it) }
        }
        return ""
    }
}
