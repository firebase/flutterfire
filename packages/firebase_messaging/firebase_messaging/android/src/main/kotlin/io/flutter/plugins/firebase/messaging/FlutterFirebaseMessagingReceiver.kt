// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Parcel
import android.os.Parcelable
import android.util.Log
import com.google.firebase.messaging.RemoteMessage
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executor
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

public class FlutterFirebaseMessagingReceiver : BroadcastReceiver() {
  override fun onReceive(context: Context, intent: Intent) {
    if (ContextHolder.getApplicationContext() == null) {
      var applicationContext = context
      if (context.applicationContext != null) {
        applicationContext = context.applicationContext
      }
      ContextHolder.setApplicationContext(applicationContext)
    }

    val remoteMessage = remoteMessageFrom(intent) ?: return
    Log.d(TAG, "broadcast received for message")

    // Keep the in-memory message available to the plugin on the main thread; it is
    // read from the main thread when a notification is tapped.
    if (remoteMessage.notification != null) {
      notifications[remoteMessage.messageId] = remoteMessage
    }

    // goAsync() keeps the broadcast alive until pendingResult.finish() so the
    // remaining work can safely run off the main thread.
    val pendingResult = goAsync()
    backgroundExecutor.execute {
      try {
        if (remoteMessage.notification != null) {
          FlutterFirebaseMessagingStore.getInstance().storeFirebaseMessage(remoteMessage)
        }

        if (FlutterFirebaseMessagingUtils.isApplicationForeground(context)) {
          FlutterFirebaseRemoteMessageDispatcher.getInstance().dispatch(remoteMessage)
          return@execute
        }

        val action = FlutterFirebaseMessagingBackgroundGate.decide(context)
        if (action == BackgroundHandlerStartDecision.Action.SKIP_AND_CLEAR) {
          FlutterFirebaseMessagingBackgroundGate.clearHandles(context)
          Log.d(
              TAG,
              "A background message was ignored because" +
                  " firebase_messaging_background_handler_enabled is false.",
          )
        } else if (action == BackgroundHandlerStartDecision.Action.SKIP) {
          Log.d(
              TAG,
              "A background message could not be handled in Dart as no onBackgroundMessage" +
                  " handler has been registered.",
          )
        }
        if (action != BackgroundHandlerStartDecision.Action.START) {
          return@execute
        }

        val onBackgroundMessageIntent =
            Intent(context, FlutterFirebaseMessagingBackgroundService::class.java)
        val parcel = Parcel.obtain()
        remoteMessage.writeToParcel(parcel, 0)
        // We write to parcel using RemoteMessage.writeToParcel() to pass entire RemoteMessage
        // as array of bytes which can be read using RemoteMessage.createFromParcel(parcel) API.
        onBackgroundMessageIntent.putExtra(
            FlutterFirebaseMessagingUtils.EXTRA_REMOTE_MESSAGE,
            parcel.marshall(),
        )

        FlutterFirebaseMessagingBackgroundService.enqueueMessageProcessing(
            context,
            onBackgroundMessageIntent,
            remoteMessage.originalPriority == RemoteMessage.PRIORITY_HIGH,
        )
      } finally {
        // Null when onReceive is called outside of a broadcast, as the e2e tests do.
        pendingResult?.finish()
      }
    }
  }

  public companion object {
    private const val TAG = "FLTFireMsgReceiver"
    private const val EXTRA_WRAPPED_INTENT = "wrapped_intent"
    private const val EXTRA_MESSAGE_TYPE = "message_type"
    private const val MESSAGE_TYPE_MESSAGE = "gcm"

    @JvmField public val notifications: HashMap<String?, RemoteMessage> = HashMap()

    // SharedPreferences writes and process-state lookups must not run on the main
    // thread: when a receiver returns, Android blocks the main thread until all
    // pending SharedPreferences.apply() writes have hit disk (QueuedWork.waitToFinish),
    // which causes ANRs under I/O pressure.
    private val backgroundExecutor: Executor = Executors.newSingleThreadExecutor()

    @JvmStatic
    @Suppress("DEPRECATION")
    public fun remoteMessageFrom(intent: Intent): RemoteMessage? {
      val extras = intent.extras
      if (extras == null) {
        Log.d(
            TAG,
            "broadcast received but intent contained no extras to process RemoteMessage. Operation" +
                " cancelled.",
        )
        return null
      }

      // The same check as CloudMessagingReceiver. The typed getter needs API 33, and AndroidX's
      // IntentCompat only relies on it from API 34.
      val wrappedIntent = intent.getParcelableExtra<Parcelable>(EXTRA_WRAPPED_INTENT)
      if (wrappedIntent is Intent) {
        Log.d(
            TAG,
            "broadcast received for notification event ${wrappedIntent.action}, not a message. " +
                "Ignored.",
        )
        return null
      }

      // FirebaseMessagingService passes a broadcast to onMessageReceived only if it has no message
      // type or gcm. Any other type is not a message.
      val messageType = intent.getStringExtra(EXTRA_MESSAGE_TYPE)
      if (messageType != null && MESSAGE_TYPE_MESSAGE != messageType) {
        Log.d(
            TAG,
            "broadcast received for message type $messageType, not a message. Ignored.",
        )
        return null
      }

      return RemoteMessage(extras)
    }

    @JvmStatic
    @Throws(InterruptedException::class)
    public fun awaitBackgroundWorkForTests() {
      val latch = CountDownLatch(1)
      backgroundExecutor.execute(latch::countDown)
      if (!latch.await(5, TimeUnit.SECONDS)) {
        throw AssertionError("background message work did not finish")
      }
    }
  }
}
