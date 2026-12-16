package com.benwo.benwo

import android.content.Context
import org.json.JSONArray

/**
 * 脑科学 1000 条：直接读 Flutter 打包进安装包的 assets/tips.json，不用另存一份。
 * 每一条都挂在一条锁机规则上（见 RuleBook），规则拦你的时候拿出来给你看。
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
}
