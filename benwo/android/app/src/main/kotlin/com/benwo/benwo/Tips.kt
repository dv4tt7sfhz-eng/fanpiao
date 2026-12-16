package com.benwo.benwo

import android.content.Context
import org.json.JSONArray

/**
 * 脑科学 1000 条，用在锁机和拦截页上：被拦住的那一刻，给你看一条和当下有关的脑科学。
 * 直接读 Flutter 打包进安装包的 assets/tips.json，不用另存一份。
 * 锁机页只挑证据「强」和「中」的条目。
 */
object Tips {
    class Tip(val cat: String, val title: String, val ev: String, val why: String, val how: String)

    @Volatile private var all: List<Tip>? = null

    fun load(ctx: Context): List<Tip> {
        all?.let { return it }
        synchronized(this) {
            all?.let { return it }
            val list = try {
                val raw = ctx.assets.open("flutter_assets/assets/tips.json").bufferedReader(Charsets.UTF_8).use { it.readText() }
                val a = JSONArray(raw)
                (0 until a.length()).mapNotNull { a.optJSONObject(it) }.map {
                    Tip(it.optString("c"), it.optString("t"), it.optString("e"), it.optString("w"), it.optString("d"))
                }
            } catch (_: Exception) {
                emptyList()
            }
            all = list
            return list
        }
    }

    /** 不同的拦截，看不同方面的脑科学 */
    fun catsFor(kind: String, lockKind: String = "", lockTitle: String = ""): List<String> = when (kind) {
        "adult" -> listOf("多巴胺、奖励与动机", "自控力与冲动", "运动与大脑", "正念、呼吸与冥想", "情绪调节")
        "limit" -> listOf("手机与碎片化", "多巴胺、奖励与动机", "时间与精力管理", "环境设计")
        "rest" -> listOf("休息、恢复与自然", "运动与大脑", "正念、呼吸与冥想", "无聊、走神与创造力")
        "protect" -> listOf("自控力与冲动", "心态、自我对话与韧性", "习惯养成")
        "lock" -> when {
            lockKind == "meet" -> listOf("社交与人际连接")
            lockTitle.contains("睡") -> listOf("睡眠")
            lockKind == "schedule" -> listOf("注意力与专注", "时间与精力管理", "环境设计", "休息、恢复与自然")
            else -> listOf("注意力与专注", "心流与刻意练习", "学习方法与记忆", "深度阅读")
        }
        else -> listOf("手机与碎片化", "多巴胺、奖励与动机", "自控力与冲动", "注意力与专注", "无聊、走神与创造力", "环境设计")
    }

    /** 按方面挑一条；shift 用来「换一条」 */
    fun pick(ctx: Context, cats: List<String>, shift: Int): Tip? {
        val a = load(ctx)
        val pool = a.filter { it.cat in cats && it.ev != "弱" }.ifEmpty { a.filter { it.cat in cats } }.ifEmpty { a }
        if (pool.isEmpty()) return null
        val day = (System.currentTimeMillis() / 86_400_000L).toInt()
        return pool[Math.floorMod(day * 7 + (System.currentTimeMillis() / 600_000L).toInt() + shift * 13, pool.size)]
    }
}
