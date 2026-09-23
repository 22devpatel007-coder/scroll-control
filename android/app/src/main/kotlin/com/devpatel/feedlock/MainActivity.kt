package com.devpatel.feedlock

import com.devpatel.feedlock.channel.MethodChannelHandler
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            MethodChannelHandler.CHANNEL_NAME
        ).setMethodCallHandler(MethodChannelHandler(this))
    }
}