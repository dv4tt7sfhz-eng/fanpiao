package com.benwo.benwo

/** 几个大家都要用的小判断：App 类别分组、时间段 */
object RuleEngine {
    val JUNK = setOf("shortvideo", "feed", "video", "game", "shopping")
    val SAFE = setOf("study", "reading", "tool")

    /** 一天里的第几分钟是不是在 [from, to) 里（可以跨过半夜） */
    fun inWindow(m: Int, from: Int, to: Int): Boolean =
        if (from == to) false else if (from < to) m in from until to else m >= from || m < to

    fun parseHm(s: String?): Int? {
        val p = s?.trim()?.split(':', '：') ?: return null
        if (p.size != 2) return null
        val h = p[0].toIntOrNull() ?: return null
        val mi = p[1].toIntOrNull() ?: return null
        if (h !in 0..24 || mi !in 0..59) return null
        return (h * 60 + mi) % 1440
    }
}
