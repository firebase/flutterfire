// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import android.app.ActivityManager
import android.app.KeyguardManager
import android.content.Context
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.RemoteMessage

internal fun interface ErrorCallback {
  public fun onError(errorDescription: String)
}

class FlutterFirebaseMessagingUtils private constructor() {
  public companion object {
    public const val IS_AUTO_INIT_ENABLED: String = "isAutoInitEnabled"
    public const val SHARED_PREFERENCES_KEY: String = "io.flutter.firebase.messaging.callback"
    public const val EXTRA_REMOTE_MESSAGE: String = "notification"
    public const val JOB_ID: Int = 2020
    private const val KEY_COLLAPSE_KEY = "collapseKey"
    private const val KEY_DATA = "data"
    private const val KEY_FROM = "from"
    private const val KEY_MESSAGE_ID = "messageId"
    private const val KEY_MESSAGE_TYPE = "messageType"
    private const val KEY_SENT_TIME = "sentTime"
    private const val KEY_TO = "to"
    private const val KEY_TTL = "ttl"

    // We are using a deprecated method 'getTo' which is not being replaced by any other method.
    // Keeping this method for backward compatibility.
    @JvmStatic
    @Suppress("DEPRECATION")
    public fun remoteMessageToMap(remoteMessage: RemoteMessage): Map<String, Any> {
      val messageMap = HashMap<String, Any>()
      val dataMap = HashMap<String, Any>()

      remoteMessage.collapseKey?.let { messageMap[KEY_COLLAPSE_KEY] = it }
      remoteMessage.from?.let { messageMap[KEY_FROM] = it }
      remoteMessage.to?.let { messageMap[KEY_TO] = it }
      remoteMessage.messageId?.let { messageMap[KEY_MESSAGE_ID] = it }
      remoteMessage.messageType?.let { messageMap[KEY_MESSAGE_TYPE] = it }

      if (remoteMessage.data.isNotEmpty()) {
        for (entry in remoteMessage.data.entries) {
          dataMap[entry.key] = entry.value
        }
      }

      messageMap[KEY_DATA] = dataMap
      messageMap[KEY_TTL] = remoteMessage.ttl
      messageMap[KEY_SENT_TIME] = remoteMessage.sentTime

      remoteMessage.notification?.let {
        messageMap["notification"] = remoteMessageNotificationToMap(it)
      }

      return messageMap
    }

    private fun remoteMessageNotificationToMap(
        notification: RemoteMessage.Notification,
    ): Map<String, Any> {
      val notificationMap = HashMap<String, Any>()
      val androidNotificationMap = HashMap<String, Any>()

      notification.title?.let { notificationMap["title"] = it }
      notification.titleLocalizationKey?.let { notificationMap["titleLocKey"] = it }
      notification.titleLocalizationArgs?.let { notificationMap["titleLocArgs"] = it.asList() }
      notification.body?.let { notificationMap["body"] = it }
      notification.bodyLocalizationKey?.let { notificationMap["bodyLocKey"] = it }
      notification.bodyLocalizationArgs?.let { notificationMap["bodyLocArgs"] = it.asList() }
      notification.channelId?.let { androidNotificationMap["channelId"] = it }
      notification.clickAction?.let { androidNotificationMap["clickAction"] = it }
      notification.color?.let { androidNotificationMap["color"] = it }
      notification.icon?.let { androidNotificationMap["smallIcon"] = it }
      notification.imageUrl?.let { androidNotificationMap["imageUrl"] = it.toString() }
      notification.link?.let { androidNotificationMap["link"] = it.toString() }
      notification.notificationCount?.let { androidNotificationMap["count"] = it }
      notification.notificationPriority?.let { androidNotificationMap["priority"] = it }
      notification.sound?.let { androidNotificationMap["sound"] = it }
      notification.ticker?.let { androidNotificationMap["ticker"] = it }
      notification.visibility?.let { androidNotificationMap["visibility"] = it }
      notification.tag?.let { androidNotificationMap["tag"] = it }

      notificationMap["android"] = androidNotificationMap
      return notificationMap
    }

    @JvmStatic
    public fun isApplicationForeground(context: Context): Boolean {
      val keyguardManager = context.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager?

      if (keyguardManager != null && keyguardManager.isKeyguardLocked) {
        return false
      }

      val activityManager =
          context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager? ?: return false
      val appProcesses = activityManager.runningAppProcesses ?: return false
      val packageName = context.packageName
      for (appProcess in appProcesses) {
        if (appProcess.importance == ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND &&
            appProcess.processName.equals(packageName)) {
          return true
        }
      }

      return false
    }

    // Extracted to handle multi-app support in the future.
    // arguments.get("appName") - to get the Firebase app name.
    @JvmStatic
    public fun getFirebaseMessagingForArguments(
        arguments: Map<String, Any>,
    ): FirebaseMessaging = FirebaseMessaging.getInstance()
  }
}
