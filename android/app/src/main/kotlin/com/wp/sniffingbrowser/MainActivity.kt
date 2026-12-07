package com.wp.sniffingbrowser

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var backHandler: BackNavigationHandler? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // 系统返回由原生接管，再问 Dart 该退网页 / 关页签 / 提示 / 切后台。
        val backChannel = MethodChannel(messenger, BackNavigationHandler.CHANNEL)
        val handler = BackNavigationHandler(this, backChannel)
        backChannel.setMethodCallHandler(handler)
        backHandler = handler
        handler.registerOnBackInvokedCallback()

        MethodChannel(messenger, MEDIA_EXPORTER_CHANNEL)
            .setMethodCallHandler(MediaExporterHandler(this))

        val transcoderChannel = MethodChannel(messenger, TRANSCODER_CHANNEL)
        transcoderChannel.setMethodCallHandler(TranscodeBridge(transcoderChannel))

        MethodChannel(messenger, THUMBNAILER_CHANNEL)
            .setMethodCallHandler(ThumbnailBridge())

        val downloadChannel = MethodChannel(messenger, DOWNLOAD_SERVICE_CHANNEL)
        DownloadServiceBridge.bind(downloadChannel)
        downloadChannel.setMethodCallHandler(DownloadServiceBridge(this, downloadChannel))
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        // API 32 及以下没有 OnBackInvokedCallback，走这里兜底。
        // API 33+ 若预测式返回已开启则不会调到这里；保留给未开启的机型。
        val handler = backHandler
        if (handler == null) {
            @Suppress("DEPRECATION")
            super.onBackPressed()
            return
        }
        handler.onBackPressed()
    }

    private companion object {
        const val MEDIA_EXPORTER_CHANNEL = "sniffingbrowser/media_exporter"
        const val TRANSCODER_CHANNEL = "sniffingbrowser/transcoder"
        const val THUMBNAILER_CHANNEL = "sniffingbrowser/thumbnailer"
        const val DOWNLOAD_SERVICE_CHANNEL = "sniffingbrowser/download_service"
    }
}
