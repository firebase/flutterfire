package io.flutter.plugins.firebase.firestore.example

import com.google.firebase.FirebaseApp
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.PersistentCacheSettings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)

    // Test-only channel used by the integration tests.
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tests/firestore_settings")
        .setMethodCallHandler { call, result ->
          when (call.method) {
            // Returns the cache size the SDK instance of a database is configured with. The
            // plugin must have created the instance, otherwise it has no cache settings.
            "cacheSizeBytes" -> {
              val app = FirebaseApp.getInstance(call.argument<String>("appName")!!)
              val databaseId = call.argument<String>("databaseId")!!
              val settings = FirebaseFirestore.getInstance(app, databaseId).firestoreSettings
              result.success((settings.cacheSettings as PersistentCacheSettings).sizeBytes)
            }
            else -> result.notImplemented()
          }
        }
  }
}
