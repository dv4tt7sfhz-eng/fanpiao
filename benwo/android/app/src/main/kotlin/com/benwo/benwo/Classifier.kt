package com.benwo.benwo

/**
 * 规则分类器：先看是哪个 App，再看屏幕上的文字，判断你在干什么（很快，每 30 秒都跑）。
 * 打开本地大脑后，大脑会在这个基础上再判断一次，更准。全部在手机上算，不联网。
 *
 * 类别：study 学习 / reading 阅读 / chat 聊天 / tool 工具 / news 新闻 / shortvideo 短视频 /
 *      feed 刷信息流 / video 长视频 / game 游戏 / shopping 购物 / adult 成人内容 / other 其他
 */
object Classifier {
    data class Result(val cat: String, val adult: Boolean)

    private val pkgCat = mapOf(
        // 短视频
        "com.ss.android.ugc.aweme" to "shortvideo", "com.ss.android.ugc.aweme.lite" to "shortvideo",
        "com.ss.android.ugc.live" to "shortvideo", "com.smile.gifmaker" to "shortvideo",
        "com.kuaishou.nebula" to "shortvideo", "com.zhiliaoapp.musically" to "shortvideo",
        "com.ss.android.ugc.trill" to "shortvideo", "com.tencent.weishi" to "shortvideo",
        "com.ss.android.article.video" to "shortvideo",
        // 信息流、社区
        "com.xingin.xhs" to "feed", "com.sina.weibo" to "feed", "com.zhihu.android" to "feed",
        "com.baidu.tieba" to "feed", "com.douban.frodo" to "feed", "com.ss.android.article.news" to "feed",
        "com.hupu.games" to "feed",
        "com.twitter.android" to "feed", "com.instagram.android" to "feed", "com.instagram.barcelona" to "feed",
        "com.reddit.frontpage" to "feed", "com.facebook.katana" to "feed", "com.tumblr" to "feed", "jp.pxv.android" to "feed",
        "com.pinterest" to "feed",
        // 新闻
        "com.tencent.news" to "news", "com.netease.newsreader.activity" to "news",
        // 长视频
        "tv.danmaku.bili" to "video", "com.tencent.qqlive" to "video", "com.qiyi.video" to "video",
        "com.youku.phone" to "video", "com.hunantv.imgo.activity" to "video",
        "com.google.android.youtube" to "video", "com.netflix.mediaclient" to "video",
        // 游戏
        "com.tencent.tmgp.sgame" to "game", "com.tencent.tmgp.pubgmhd" to "game", "com.tencent.jkchess" to "game",
        "com.netease.party" to "game", "com.tencent.lolm" to "game",
        // 购物
        "com.taobao.taobao" to "shopping", "com.xunmeng.pinduoduo" to "shopping",
        "com.jingdong.app.mall" to "shopping", "com.taobao.idlefish" to "shopping",
        // 聊天
        "com.tencent.mm" to "chat", "com.tencent.mobileqq" to "chat",
        "org.telegram.messenger" to "chat", "org.telegram.messenger.web" to "chat", "org.thunderdog.challegram" to "chat",
        "com.discord" to "chat", "com.whatsapp" to "chat", "jp.naver.line.android" to "chat",
        // 学习
        "com.youdao.dict" to "study", "com.eusoft.eudic" to "study", "com.duolingo" to "study",
        "com.jiongji.andriod.card" to "study", "com.netease.edu.ucmooc" to "study", "com.chaoxing.mobile" to "study",
        "com.baidu.homework" to "study", "com.ichi2.anki" to "study",
        // 阅读
        "com.tencent.weread" to "reading", "com.chaozh.iReaderFree" to "reading", "com.amazon.kindle" to "reading",
        // 工具
        "com.alibaba.android.rimet" to "tool", "com.ss.android.lark" to "tool", "cn.wps.moffice_eng" to "tool",
    )
    private val prefixCat = listOf("com.tencent.tmgp." to "game", "com.miHoYo." to "game", "com.hypergryph." to "game")
    val BROWSERS = setOf(
        "com.android.chrome", "com.UCMobile", "com.tencent.mtt", "com.quark.browser", "com.huawei.browser",
        "com.heytap.browser", "com.vivo.browser", "com.android.browser", "com.microsoft.emmx", "org.mozilla.firefox",
        "com.sec.android.app.sbrowser", "com.mi.globalbrowser", "com.opera.browser", "com.opera.mini.native",
        "com.brave.browser", "mark.via", "mark.via.gp", "com.kiwibrowser.browser", "com.duckduckgo.mobile.android",
        "org.mozilla.focus", "com.hihonor.baidu.browser", "com.baidu.searchbox", "com.qihoo.browser", "com.oupeng.browser",
    )
    private val browsers get() = BROWSERS

    fun isBrowser(p: String) = p in BROWSERS

    /** 浏览器里的无痕 / 隐身模式（这些字只出现在浏览器自己的界面上） */
    val INCOGNITO = listOf(
        "无痕模式", "无痕浏览", "无痕窗口", "无痕标签", "隐身模式", "隐身窗口", "隐身标签", "隐私浏览", "私密浏览",
        "秘密模式", "Incognito", "InPrivate", "Private browsing", "Private tab",
    )

    // 成人内容：强词出现一个就算；弱词要出现两个，减少误判（比如新闻里提到「扫黄」）
    private val adultStrong = listOf("pornhub", "xvideos", "xhamster", "xnxx", "onlyfans", "hentai", "黄片", "成人视频", "成人影片", "里番")
    private val adultWeak = listOf("色情", "18禁", "无码", "福利姬", "nsfw", "porn", "成人内容", "约炮")

    private val studyWords = listOf(
        "学习", "课程", "教程", "讲解", "复习", "考试", "单词", "英语", "数学", "物理", "化学", "编程", "论文", "笔记", "网课",
        "知识点", "lecture", "tutorial", "course", "vocabulary", "grammar",
        "讲座", "习题", "考研", "四级", "六级", "高数", "线代", "微积分", "定理", "公式", "作业", "期末", "公开课", "第一讲", "章节",
    )
    private val funWords = listOf("搞笑", "鬼畜", "直播", "抽奖", "八卦", "吃瓜", "综艺", "短剧", "整活", "名场面", "颜值", "热搜", "爆笑")

    fun categoryOf(p: String): String =
        pkgCat[p] ?: Sites.of(p)?.cat ?: prefixCat.firstOrNull { p.startsWith(it.first) }?.second ?: "other"

    /** 视频网站上看课：标题里有学习的词、没有娱乐的词（和电脑版一样） */
    fun lesson(title: String): Boolean {
        val low = title.lowercase()
        return studyWords.any { low.contains(it) } && funWords.none { low.contains(it) }
    }

    fun classify(p: String, text: String): Result {
        val low = text.lowercase()
        val adult = adultStrong.any { low.contains(it) } || adultWeak.count { low.contains(it) } >= 2
        var cat = categoryOf(p)
        if (cat == "other" || cat == "video" || p in browsers) {
            val s = studyWords.count { low.contains(it) }
            val f = funWords.count { low.contains(it) }
            if (s >= 2 && s > f) cat = "study"
            else if (f >= 2 && f > s) cat = if (cat == "video") "video" else "feed"
        }
        if (adult) cat = "adult"
        return Result(cat, adult)
    }
}
