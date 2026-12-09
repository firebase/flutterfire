// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.Parcel
import android.util.Log
import com.google.firebase.messaging.RemoteMessage
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.FlutterCallbackInformation
import java.util.concurrent.CountDownLatch
import java.util.concurrent.atomic.AtomicBoolean

public class FlutterFirebaseMessagingBackgroundExecutor : MethodChannel.MethodCallHandler {
  private val isCallbackDispatcherReady = AtomicBoolean(false)

  // The engine is created only after Flutter finishes loading, so later service starts must not
  // post another start.
  private val isBackgroundIsolateStarted = AtomicBoolean(false)

  private var backgroundChannel: MethodChannel? = null
  private var backgroundFlutterEngine: FlutterEngine? = null

  public fun isNotRunning(): Boolean = !isCallbackDispatcherReady.get()

  public fun isolateStartRequested(): Boolean = isBackgroundIsolateStarted.get()

  private fun onInitialized() {
    isCallbackDispatcherReady.set(true)
    FlutterFirebaseMessagingBackgroundService.onInitialized()
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    try {
      if (call.method == "MessagingBackground#initialized") {
        onInitialized()
        result.success(true)
      } else {
        result.notImplemented()
      }
    } catch (exception: PluginRegistrantException) {
      result.error("error", "Flutter FCM error: ${exception.message}", null)
    }
  }

  public fun startBackgroundIsolate() {
    if (isNotRunning()) {
      val callbackHandle = getPluginCallbackHandle()
      if (callbackHandle != 0L) {
        startBackgroundIsolate(callbackHandle)
      }
    }
  }

  public fun startBackgroundIsolate(callbackHandle: Long) {
    if (!isBackgroundIsolateStarted.compareAndSet(false, true)) {
      Log.i(TAG, "Background isolate already started.")
      return
    }

    val loader = FlutterInjector.instance().flutterLoader()
    val mainHandler = Handler(Looper.getMainLooper())
    mainHandler.post {
      val context = ContextHolder.getApplicationContext()!!
      loader.startInitialization(context)
      loader.ensureInitializationCompleteAsync(context, null, mainHandler) {
        val appBundlePath = loader.findAppBundlePath()
        val assets = ContextHolder.getApplicationContext()!!.assets
        if (isNotRunning()) {
          Log.i(TAG, "Creating background FlutterEngine instance.")
          backgroundFlutterEngine = FlutterEngine(ContextHolder.getApplicationContext()!!)
          // We need to create an instance of `FlutterEngine` before looking up the
          // callback. If we don't, the callback cache won't be initialized and the
          // lookup will fail.
          val flutterCallback = FlutterCallbackInformation.lookupCallbackInformation(callbackHandle)

          if (flutterCallback == null) {
            Log.e(TAG, "Failed to find registered callback")
            return@ensureInitializationCompleteAsync
          }

          val executor = backgroundFlutterEngine!!.dartExecutor
          initializeMethodChannel(executor)
          val dartCallback = DartExecutor.DartCallback(assets, appBundlePath, flutterCallback)
          executor.executeDartCallback(dartCallback)
        }
      }
    }
  }

  public fun isDartBackgroundHandlerRegistered(): Boolean {
    val context = ContextHolder.getApplicationContext()
    if (context != null && FlutterFirebaseMessagingBackgroundGate.handlerDisabled(context)) {
      return false
    }
    return getPluginCallbackHandle() != 0L
  }

  public fun executeDartCallbackInBackgroundIsolate(
      intent: Intent,
      latch: CountDownLatch?,
  ) {
    if (backgroundFlutterEngine == null) {
      Log.i(
          TAG,
          "A background message could not be handled in Dart as no onBackgroundMessage handler has" +
              " been registered.",
      )
      return
    }

    val result =
        if (latch == null) {
          null
        } else {
          object : MethodChannel.Result {
            override fun success(result: Any?) {
              latch.countDown()
            }

            override fun error(
                errorCode: String,
                errorMessage: String?,
                errorDetails: Any?,
            ) {
              latch.countDown()
            }

            override fun notImplemented() {
              latch.countDown()
            }
          }
        }

    val parcelBytes = intent.getByteArrayExtra(FlutterFirebaseMessagingUtils.EXTRA_REMOTE_MESSAGE)
    if (parcelBytes != null) {
      val parcel = Parcel.obtain()
      try {
        parcel.unmarshall(parcelBytes, 0, parcelBytes.size)
        parcel.setDataPosition(0)
        val remoteMessage = RemoteMessage.CREATOR.createFromParcel(parcel)
        val remoteMessageMap = FlutterFirebaseMessagingUtils.remoteMessageToMap(remoteMessage)

        backgroundChannel!!.invokeMethod(
            "MessagingBackground#onMessage",
            hashMapOf<String, Any>(
                "userCallbackHandle" to getUserCallbackHandle(),
                "message" to remoteMessageMap,
            ),
            result,
        )
      } finally {
        parcel.recycle()
      }
    } else {
      Log.e(TAG, "RemoteMessage byte array not found in Intent.")
    }
  }

  private fun getUserCallbackHandle(): Long {
    val preferences =
        ContextHolder.getApplicationContext()!!.getSharedPreferences(
            FlutterFirebaseMessagingUtils.SHARED_PREFERENCES_KEY, 0)
    return preferences.getLong(USER_CALLBACK_HANDLE_KEY, 0)
  }

  private fun getPluginCallbackHandle(): Long =
      readPluginCallbackHandle(ContextHolder.getApplicationContext())

  private fun initializeMethodChannel(isolate: BinaryMessenger) {
    backgroundChannel = MethodChannel(isolate, "plugins.flutter.io/firebase_messaging_background")
    backgroundChannel!!.setMethodCallHandler(this)
  }

  public companion object {
    private const val TAG = "FLTFireBGExecutor"
    public const val CALLBACK_HANDLE_KEY: String = "callback_handle"
    public const val USER_CALLBACK_HANDLE_KEY: String = "user_callback_handle"

    @JvmStatic
    public fun setCallbackDispatcher(callbackHandle: Long) {
      val context = ContextHolder.getApplicationContext()
      if (context == null) {
        Log.e(TAG, "Context is null, cannot continue.")
        return
      }
      val preferences =
          context.getSharedPreferences(FlutterFirebaseMessagingUtils.SHARED_PREFERENCES_KEY, 0)
      preferences.edit().putLong(CALLBACK_HANDLE_KEY, callbackHandle).apply()
    }

    @JvmStatic
    public fun setUserCallbackHandle(callbackHandle: Long) {
      val context = ContextHolder.getApplicationContext()!!
      val preferences =
          context.getSharedPreferences(FlutterFirebaseMessagingUtils.SHARED_PREFERENCES_KEY, 0)
      preferences.edit().putLong(USER_CALLBACK_HANDLE_KEY, callbackHandle).apply()
    }

    @JvmStatic
    public fun readPluginCallbackHandle(context: Context?): Long {
      if (context == null) {
        return 0L
      }
      val preferences =
          context.getSharedPreferences(FlutterFirebaseMessagingUtils.SHARED_PREFERENCES_KEY, 0)
      return preferences.getLong(CALLBACK_HANDLE_KEY, 0L)
    }

    @JvmStatic
    public fun clearCallbackHandles(context: Context?) {
      if (context == null) {
        return
      }
      val preferences =
          context.getSharedPreferences(FlutterFirebaseMessagingUtils.SHARED_PREFERENCES_KEY, 0)
      preferences.edit().remove(CALLBACK_HANDLE_KEY).remove(USER_CALLBACK_HANDLE_KEY).apply()
    }
  }
}
