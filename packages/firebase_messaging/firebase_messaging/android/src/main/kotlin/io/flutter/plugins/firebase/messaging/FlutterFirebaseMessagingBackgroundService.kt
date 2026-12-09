// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import android.content.Context
import android.content.Intent
import android.os.Handler
import android.util.Log
import java.util.Collections
import java.util.LinkedList
import java.util.concurrent.CountDownLatch

public class FlutterFirebaseMessagingBackgroundService : JobIntentService() {
  override fun onCreate() {
    super.onCreate()
    if (flutterBackgroundExecutor == null) {
      flutterBackgroundExecutor = FlutterFirebaseMessagingBackgroundExecutor()
    }
    val action = FlutterFirebaseMessagingBackgroundGate.decide(this)
    if (action == BackgroundHandlerStartDecision.Action.SKIP_AND_CLEAR) {
      FlutterFirebaseMessagingBackgroundGate.clearHandlesAsync(this)
    }
    if (action != BackgroundHandlerStartDecision.Action.START) {
      return
    }
    flutterBackgroundExecutor!!.startBackgroundIsolate()
  }

  override fun onHandleWork(intent: Intent) {
    val executor = flutterBackgroundExecutor!!
    if (!executor.isDartBackgroundHandlerRegistered()) {
      Log.w(
          TAG,
          "A background message could not be handled in Dart as no onBackgroundMessage handler has" +
              " been registered.",
      )
      return
    }

    synchronized(messagingQueue) {
      if (executor.isNotRunning()) {
        Log.i(TAG, "Service has not yet started, messages will be queued.")
        messagingQueue.add(intent)
        return
      }
    }

    val latch = CountDownLatch(1)
    Handler(mainLooper).post { executor.executeDartCallbackInBackgroundIsolate(intent, latch) }

    try {
      latch.await()
    } catch (exception: InterruptedException) {
      Log.i(TAG, "Exception waiting to execute Dart callback", exception)
    }
  }

  public companion object {
    private const val TAG = "FLTFireMsgService"
    private val messagingQueue: MutableList<Intent> = Collections.synchronizedList(LinkedList())
    private var flutterBackgroundExecutor: FlutterFirebaseMessagingBackgroundExecutor? = null

    @JvmStatic
    public fun enqueueMessageProcessing(
        context: Context,
        messageIntent: Intent,
        isHighPriority: Boolean,
    ) {
      JobIntentService.enqueueWork(
          context,
          FlutterFirebaseMessagingBackgroundService::class.java,
          FlutterFirebaseMessagingUtils.JOB_ID,
          messageIntent,
          isHighPriority,
      )
    }

    @JvmStatic
    public fun onInitialized() {
      Log.i(TAG, "FlutterFirebaseMessagingBackgroundService started!")
      synchronized(messagingQueue) {
        for (intent in messagingQueue) {
          flutterBackgroundExecutor!!.executeDartCallbackInBackgroundIsolate(intent, null)
        }
        messagingQueue.clear()
      }
    }

    @JvmStatic
    public fun setCallbackDispatcher(callbackHandle: Long) {
      FlutterFirebaseMessagingBackgroundExecutor.setCallbackDispatcher(callbackHandle)
    }

    @JvmStatic
    public fun setUserCallbackHandle(callbackHandle: Long) {
      FlutterFirebaseMessagingBackgroundExecutor.setUserCallbackHandle(callbackHandle)
    }

    @JvmStatic
    public fun isolateStartRequested(): Boolean =
        flutterBackgroundExecutor?.isolateStartRequested() == true

    @JvmStatic
    public fun resetExecutorForTests() {
      flutterBackgroundExecutor = null
    }
  }
}
