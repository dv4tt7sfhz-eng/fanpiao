package com.benwo.benwo

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.service.quicksettings.TileService

/** 下拉菜单里的「救大脑」：刷的时候往下一拉就点得到 */
class SaveTile : TileService() {
    fun intent(): Intent = Intent(this, MainActivity::class.java).putExtra("route", "save").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)

    @SuppressLint("StartActivityAndCollapseDeprecated")
    override fun onClick() {
        val i = intent()
        // 锁着屏的时候先解锁
        if (isLocked) { unlockAndRun { startActivity(i) }; return }
        if (Build.VERSION.SDK_INT >= 34) startActivityAndCollapse(PendingIntent.getActivity(this, 9, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
        else @Suppress("DEPRECATION") startActivityAndCollapse(i)
    }
}
