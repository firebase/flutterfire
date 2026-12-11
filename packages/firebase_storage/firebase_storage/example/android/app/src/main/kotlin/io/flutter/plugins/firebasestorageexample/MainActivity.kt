package io.flutter.plugins.firebasestorageexample

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tests/second_engine")
        .setMethodCallHandler { call, result ->
          when (call.method) {
            "createAndDestroy" -> {
              FlutterEngine(applicationContext).destroy()
              result.success(null)
            }
            else -> result.notImplemented()
          }
        }
  }
}
