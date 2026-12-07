package com.wp.sniffingbrowser

import android.app.Activity
import android.os.Build
import android.util.Log
import android.window.OnBackInvokedCallback
import android.window.OnBackInvokedDispatcher
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * 接管 Android 物理/手势返回键。
 *
 * 为什么不让 Flutter 的 PopScope 处理：
 * - Android 13+ 的预测式返回和 flutter_inappwebview 的 PlatformView 会抢先
 *   消费返回事件，PopScope 在真机上收不到回调；
 * - WebView 有历史时系统返回直接退 Activity，网页根本退不动。
 *
 * 这里两条路径都拦下来，统一问 Dart 该怎么处理：
 * Dart 回 true 表示「确认离开界面」，才 moveTaskToBack(true) 把任务切到后台；
 * 其余情况（收键盘、退二级页、网页后退、关页签、首页首次提示）一律不动。
 */
class BackNavigationHandler(
    private val activity: Activity,
    private val channel: MethodChannel,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "sniffingbrowser/back_navigation"
        private const val TAG = "BackNav"
    }

    private var handling = false

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        // 这个通道只由 Dart 主动调用（原生不 invoke），留空只为符合接口。
        result.notImplemented()
    }

    /** 统一入口：问 Dart 这次返回该不该退出。 */
    fun onBackPressed() {
        // 预测式返回一次手势可能连来两次，且 Dart 侧还在处理上一次时不要并发问。
        if (handling) {
            Log.d(TAG, "返回处理中，忽略重复回调")
            return
        }
        handling = true
        Log.d(TAG, "返回键到达原生层，询问 Dart")

        channel.invokeMethod(
            "backPressed",
            null,
            object : MethodChannel.Result {
                override fun success(result: Any?) {
                    handling = false
                    val leave = result as? Boolean ?: false
                    Log.d(TAG, "Dart 返回 leave=$leave")
                    if (leave) {
                        // 首页二次返回只把任务切到后台，保留页签 / WebView / 下载队列，
                        // 下次从桌面图标回来接近热启动；不用 finish() 销毁 Activity。
                        activity.runOnUiThread { activity.moveTaskToBack(true) }
                    }
                }

                override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
                    handling = false
                    // 询问失败时保守处理：不退出，交还用户再次操作。
                    Log.w(TAG, "询问 Dart 失败: $errorCode / $errorMessage")
                }

                override fun notImplemented() {
                    handling = false
                    Log.w(TAG, "Dart 未实现 backPressed")
                }
            },
        )
    }

    /** Android 13+：注册预测式返回回调，拦下系统返回。 */
    fun registerOnBackInvokedCallback() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            // PRIORITY_OVERLAY 高于 Flutter engine 自己注册的 PRIORITY_DEFAULT，
            // 确保物理/手势返回先到我们这里，由 Dart 统一决策。
            activity.onBackInvokedDispatcher.registerOnBackInvokedCallback(
                OnBackInvokedDispatcher.PRIORITY_OVERLAY,
                OnBackInvokedCallback { onBackPressed() },
            )
            Log.d(TAG, "已注册 OnBackInvokedCallback (API ${Build.VERSION.SDK_INT})")
        }
    }
}
