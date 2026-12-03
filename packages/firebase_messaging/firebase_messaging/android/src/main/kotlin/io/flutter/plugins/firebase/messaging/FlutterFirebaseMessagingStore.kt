// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import android.content.Context
import android.content.SharedPreferences
import com.google.firebase.messaging.RemoteMessage
import java.util.regex.Pattern
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

public class FlutterFirebaseMessagingStore {
  private val delimiter = ","
  private var preferences: SharedPreferences? = null

  private fun getPreferences(): SharedPreferences {
    if (preferences == null) {
      preferences =
          ContextHolder.getApplicationContext()!!.getSharedPreferences(
              PREFERENCES_FILE, Context.MODE_PRIVATE)
    }
    return preferences!!
  }

  public fun setPreferencesStringValue(key: String?, value: String) {
    getPreferences().edit().putString(key, value).apply()
  }

  public fun getPreferencesStringValue(key: String?, defaultValue: String?): String? =
      getPreferences().getString(key, defaultValue)

  public fun storeFirebaseMessage(remoteMessage: RemoteMessage) {
    val messageId = remoteMessage.messageId
    val remoteMessageString =
        JSONObject(FlutterFirebaseMessagingUtils.remoteMessageToMap(remoteMessage)).toString()
    setPreferencesStringValue(messageId, remoteMessageString)

    // Note that this is using a comma delimited string to preserve ordering. We could use a String
    // Set on SharedPreferences but this won't guarantee ordering when we want to remove the oldest
    // added ids.
    var notifications = getPreferencesStringValue(KEY_NOTIFICATION_IDS, "")!!
    notifications += messageId + delimiter

    val allNotificationList = ArrayList(Pattern.compile(delimiter).split(notifications).asList())
    if (allNotificationList.size > MAX_SIZE_NOTIFICATIONS) {
      val firstRemoteMessageId = allNotificationList[0]
      getPreferences().edit().remove(firstRemoteMessageId).apply()
      notifications = notifications.replace(firstRemoteMessageId + delimiter, "")
    }

    setPreferencesStringValue(KEY_NOTIFICATION_IDS, notifications)
  }

  public fun getFirebaseMessageMap(remoteMessageId: String?): Map<String, Any>? {
    val remoteMessageString = getPreferencesStringValue(remoteMessageId, null)
    if (remoteMessageString != null) {
      try {
        return jsonObjectToMap(JSONObject(remoteMessageString))
      } catch (exception: JSONException) {
        exception.printStackTrace()
      }
    }
    return null
  }

  public fun removeFirebaseMessage(remoteMessageId: String?) {
    getPreferences().edit().remove(remoteMessageId).apply()
    var notifications = getPreferencesStringValue(KEY_NOTIFICATION_IDS, "")!!
    if (notifications.isNotEmpty()) {
      notifications = notifications.replace(remoteMessageId + delimiter, "")
      setPreferencesStringValue(KEY_NOTIFICATION_IDS, notifications)
    }
  }

  @Throws(JSONException::class)
  private fun jsonObjectToMap(jsonObject: JSONObject): Map<String, Any> {
    val map = HashMap<String, Any>()
    val keys = jsonObject.keys()
    while (keys.hasNext()) {
      val key = keys.next()
      var value = jsonObject.get(key)
      if (value is JSONArray) {
        value = jsonArrayToList(value)
      } else if (value is JSONObject) {
        value = jsonObjectToMap(value)
      }
      map[key] = value
    }
    return map
  }

  @Throws(JSONException::class)
  public fun jsonArrayToList(array: JSONArray): List<Any> {
    val list = ArrayList<Any>()
    for (index in 0 until array.length()) {
      var value = array.get(index)
      if (value is JSONArray) {
        value = jsonArrayToList(value)
      } else if (value is JSONObject) {
        value = jsonObjectToMap(value)
      }
      list.add(value)
    }
    return list
  }

  public companion object {
    private const val PREFERENCES_FILE = "io.flutter.plugins.firebase.messaging"
    private const val KEY_NOTIFICATION_IDS = "notification_ids"
    private const val MAX_SIZE_NOTIFICATIONS = 100
    private var instance: FlutterFirebaseMessagingStore? = null

    @JvmStatic
    public fun getInstance(): FlutterFirebaseMessagingStore {
      if (instance == null) {
        instance = FlutterFirebaseMessagingStore()
      }
      return instance!!
    }
  }
}
