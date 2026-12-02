// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import com.google.firebase.messaging.RemoteMessage
import java.util.ArrayDeque
import java.util.concurrent.Executor

class FlutterFirebaseRemoteMessageDispatcher
public constructor(
    private val mainThread: Executor,
    private val clock: Clock,
    private val everyMessageListener: Listener?,
) {
  public fun interface Listener {
    public fun onRemoteMessage(message: RemoteMessage)
  }

  public fun interface Clock {
    public fun elapsedRealtime(): Long
  }

  private class PendingMessage(
      val message: RemoteMessage,
      val receivedAt: Long,
  )

  // Only accessed on the main thread.
  private val listeners: MutableList<Listener> = ArrayList()
  private val pendingMessages = ArrayDeque<PendingMessage>()

  // Logged once until messages are delivered again, apps may never listen.
  private var loggedDroppedMessages = false

  public fun dispatch(message: RemoteMessage) {
    mainThread.execute { deliver(message) }
  }

  public fun addListener(listener: Listener) {
    listeners.add(listener)
    loggedDroppedMessages = false
    val now = clock.elapsedRealtime()
    while (!pendingMessages.isEmpty()) {
      val pending = pendingMessages.poll() ?: break
      if (now - pending.receivedAt <= PENDING_MESSAGE_LIFETIME_MS) {
        listener.onRemoteMessage(pending.message)
      } else {
        logDroppedMessage(pending.message, "no engine listened to onMessage in time")
      }
    }
  }

  public fun removeListener(listener: Listener) {
    listeners.remove(listener)
  }

  private fun logDroppedMessage(message: RemoteMessage, reason: String) {
    if (!loggedDroppedMessages) {
      loggedDroppedMessages = true
      Log.w(TAG, "Dropped foreground message ${message.messageId}: $reason.")
    }
  }

  private fun deliver(message: RemoteMessage) {
    everyMessageListener?.onRemoteMessage(message)
    if (listeners.isEmpty()) {
      pendingMessages.add(PendingMessage(message, clock.elapsedRealtime()))
      if (pendingMessages.size > MAX_PENDING_MESSAGES) {
        val dropped = pendingMessages.poll()
        if (dropped != null) {
          logDroppedMessage(dropped.message, "too many waiting for onMessage")
        }
      }
      return
    }
    // Copy: a listener may remove itself while handling the message.
    for (listener in ArrayList(listeners)) {
      listener.onRemoteMessage(message)
    }
  }

  public companion object {
    private const val TAG = "FLTFireMsgDispatcher"
    public const val MAX_PENDING_MESSAGES: Int = 50
    public const val PENDING_MESSAGE_LIFETIME_MS: Long = 60_000

    private var instance: FlutterFirebaseRemoteMessageDispatcher? = null

    @JvmStatic
    @Synchronized
    @Suppress("DEPRECATION")
    public fun getInstance(): FlutterFirebaseRemoteMessageDispatcher {
      if (instance == null) {
        val mainHandler = Handler(Looper.getMainLooper())
        instance =
            FlutterFirebaseRemoteMessageDispatcher(
                Executor { command -> mainHandler.post(command) },
                SystemClock::elapsedRealtime,
            ) { message ->
              FlutterFirebaseRemoteMessageLiveData.getInstance().notifyObservers(message)
            }
      }
      return instance!!
    }
  }
}
