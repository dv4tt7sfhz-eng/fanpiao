package com.benwo.benwo

import android.app.admin.DeviceAdminReceiver
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent

/**
 * 防冲动卸载（可选）：打开「设备管理」以后，卸载本我之前要先去系统设置里把它关掉，多一道门。
 * 本我不用任何设备管理的能力（不锁屏、不清数据），只是借这道门。
 * 配合「设置保护」：去关它的那个页面里有「本我」和「设备管理」，会先被拦下来，要等 60 秒。
 */
class BenwoAdmin : DeviceAdminReceiver() {
    override fun onDisableRequested(context: Context, intent: Intent): CharSequence =
        "关掉以后，本我就不能防止你冲动卸载了。如果是冲动想关，先做 3 分钟冲动冲浪，冷静下来再决定。"

    companion object {
        fun component(ctx: Context) = ComponentName(ctx, BenwoAdmin::class.java)

        fun active(ctx: Context): Boolean = try {
            (ctx.getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager).isAdminActive(component(ctx))
        } catch (_: Throwable) {
            false
        }

        fun request(ctx: Context): Intent = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN)
            .putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, component(ctx))
            .putExtra(DevicePolicyManager.EXTRA_ADD_EXPLANATION, "打开以后，要先在系统设置里关掉这个保护，才能卸载本我。冲动想卸载的时候，多一道门。本我不会用它锁屏或清除数据。")
    }
}
