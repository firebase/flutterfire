// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.util.Log
import androidx.annotation.RequiresApi
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.lifecycle.Observer
import com.google.android.gms.tasks.Task
import com.google.android.gms.tasks.TaskCompletionSource
import com.google.android.gms.tasks.Tasks
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.Constants
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.MessagingAnalytics
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.PluginRegistry.NewIntentListener
import io.flutter.plugins.firebase.core.FlutterFirebasePlugin
import io.flutter.plugins.firebase.core.FlutterFirebasePluginRegistry
import java.util.ArrayDeque
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlinx.coroutines.suspendCancellableCoroutine

class FlutterFirebaseMessagingPlugin :
    FlutterFirebasePlugin,
    NewIntentListener,
    FlutterPlugin,
    ActivityAware,
    FirebaseMessagingHostApi {
  private val consumedInitialMessages = HashMap<String, Boolean>()
  private val recentlyLoggedMessageIds = ArrayDeque<String>(RECENTLY_LOGGED_MESSAGE_IDS_MAX_SIZE)
  private var messenger: BinaryMessenger? = null
  private var mainActivity: Activity? = null

  private val remoteMessageDispatcher = FlutterFirebaseRemoteMessageDispatcher.getInstance()
  private var listeningToForegroundMessages = false
  private val liveDataToken = FlutterFirebaseTokenLiveData.getInstance()
  private var tokenObserver: Observer<String>? = null
  private val liveDataRegistered = FlutterFirebaseRegisteredLiveData.getInstance()
  private var registeredObserver: Observer<String>? = null
  private val liveDataUnregistered = FlutterFirebaseUnregisteredLiveData.getInstance()
  private var unregisteredObserver: Observer<String>? = null

  // Kept as the map sent to Dart: a message restored from the store cannot be rebuilt as a
  // RemoteMessage without losing fields such as from, sentTime and the notification.
  private var initialMessage: Map<String, Any>? = null

  private var permissionManager: FlutterFirebasePermissionManager? = null
  private var onMessageEvents: EventChannel? = null
  private var onMessageSink: EventChannel.EventSink? = null
  private lateinit var remoteMessageListener: FlutterFirebaseRemoteMessageDispatcher.Listener
  private var openedAppEvents: EarlyEventChannel? = null
  private var tokenEvents: EarlyEventChannel? = null
  private var registeredEvents: EarlyEventChannel? = null
  private var unregisteredEvents: EarlyEventChannel? = null

  private fun initInstance(binaryMessenger: BinaryMessenger) {
    messenger = binaryMessenger
    permissionManager = FlutterFirebasePermissionManager()
    FirebaseMessagingHostApi.setUp(binaryMessenger, this)

    onMessageEvents =
        EventChannel(binaryMessenger, ON_MESSAGE_CHANNEL).also { channel ->
          channel.setStreamHandler(
              object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                  onMessageSink = events
                  if (!listeningToForegroundMessages) {
                    listeningToForegroundMessages = true
                    remoteMessageDispatcher.addListener(remoteMessageListener)
                  }
                }

                override fun onCancel(arguments: Any?) {
                  listeningToForegroundMessages = false
                  remoteMessageDispatcher.removeListener(remoteMessageListener)
                  onMessageSink = null
                }
              },
          )
        }
    openedAppEvents = EarlyEventChannel(binaryMessenger, ON_MESSAGE_OPENED_APP_CHANNEL)
    tokenEvents = EarlyEventChannel(binaryMessenger, ON_TOKEN_REFRESH_CHANNEL)
    registeredEvents = EarlyEventChannel(binaryMessenger, ON_REGISTERED_CHANNEL)
    unregisteredEvents = EarlyEventChannel(binaryMessenger, ON_UNREGISTERED_CHANNEL)

    remoteMessageListener =
        FlutterFirebaseRemoteMessageDispatcher.Listener { remoteMessage ->
          onMessageSink?.success(FlutterFirebaseMessagingUtils.remoteMessageToMap(remoteMessage))
        }
    tokenObserver = Observer { token -> tokenEvents?.emit(token) }
    registeredObserver = Observer { fid -> registeredEvents?.emit(fid) }
    unregisteredObserver = Observer { fid -> unregisteredEvents?.emit(fid) }
    // Removed in onDetachedFromEngine. observeForever needs no LifecycleOwner.
    liveDataToken.observeForever(tokenObserver!!)
    liveDataRegistered.observeForever(registeredObserver!!)
    liveDataUnregistered.observeForever(unregisteredObserver!!)

    FlutterFirebasePluginRegistry.registerPlugin(LEGACY_CHANNEL_NAME, this)
  }

  override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    ContextHolder.setApplicationContext(binding.applicationContext)
    initInstance(binding.binaryMessenger)
  }

  override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    tokenObserver?.let { liveDataToken.removeObserver(it) }
    if (listeningToForegroundMessages) {
      remoteMessageDispatcher.removeListener(remoteMessageListener)
      listeningToForegroundMessages = false
    }
    registeredObserver?.let { liveDataRegistered.removeObserver(it) }
    unregisteredObserver?.let { liveDataUnregistered.removeObserver(it) }
    onMessageEvents?.setStreamHandler(null)
    onMessageSink = null
    openedAppEvents?.dispose()
    tokenEvents?.dispose()
    registeredEvents?.dispose()
    unregisteredEvents?.dispose()
    FirebaseMessagingHostApi.setUp(binding.binaryMessenger, null)
    messenger = null
  }

  override fun onAttachedToActivity(binding: ActivityPluginBinding) {
    binding.addOnNewIntentListener(this)
    binding.addRequestPermissionsResultListener(permissionManager!!)
    mainActivity = binding.activity
    val intent = mainActivity?.intent
    if (intent?.extras != null) {
      if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY !=
          Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) {
        // Terminated launch: getInitialMessage() owns this tap. Do not also fire
        // onMessageOpenedApp (firebase/flutterfire#18661). The Messaging SDK already logged
        // notification_open from FcmLifecycleCallbacks#onActivityCreated.
        handleNotificationIntent(intent, shouldNotifyStream = false)
      }
    }
  }

  override fun onDetachedFromActivityForConfigChanges() {
    mainActivity = null
  }

  override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
    binding.addOnNewIntentListener(this)
    mainActivity = binding.activity
  }

  override fun onDetachedFromActivity() {
    mainActivity = null
  }

  override suspend fun getInitialMessage(appName: String): FcmRemoteMessage? {
    val map = awaitTask(getInitialMessageTask()) ?: return null
    return mapToRemoteMessage(map)
  }

  override suspend fun deleteToken(appName: String) {
    awaitVoid(deleteTokenTask())
  }

  override suspend fun getToken(appName: String): String? {
    val result = awaitTask(getTokenTask())
    return result["token"] as String?
  }

  override suspend fun register(appName: String) {
    awaitVoid(registerTask())
  }

  override suspend fun unregister(appName: String) {
    awaitVoid(unregisterTask())
  }

  override suspend fun getNotificationSettings(appName: String): FcmNotificationSettings {
    return settingsFromMap(awaitTask(getPermissions()))
  }

  override suspend fun requestPermission(appName: String): FcmNotificationSettings {
    val task =
        if (Build.VERSION.SDK_INT >= 33) {
          requestPermissions()
        } else {
          getPermissions()
        }
    return settingsFromMap(awaitTask(task))
  }

  override suspend fun setAutoInitEnabled(appName: String, enabled: Boolean): Boolean {
    val result = awaitTask(setAutoInitEnabledTask(appName, enabled))
    return result[FlutterFirebaseMessagingUtils.IS_AUTO_INIT_ENABLED] as Boolean
  }

  override suspend fun subscribeToTopic(appName: String, topic: String) {
    awaitVoid(subscribeToTopicTask(appName, topic))
  }

  override suspend fun unsubscribeFromTopic(appName: String, topic: String) {
    awaitVoid(unsubscribeFromTopicTask(appName, topic))
  }

  override suspend fun setDeliveryMetricsExportToBigQuery(appName: String, enabled: Boolean) {
    awaitVoid(setDeliveryMetricsExportToBigQueryTask(appName, enabled))
  }

  override suspend fun startBackgroundIsolate(
      pluginCallbackHandle: Long,
      userCallbackHandle: Long,
  ) {
    // Only save the callback handles. The isolate starts in
    // FlutterFirebaseMessagingBackgroundService.onCreate when a message arrives. Starting it
    // here caused a duplicate Dart main() in the call stack (#17163).
    FlutterFirebaseMessagingBackgroundService.setCallbackDispatcher(pluginCallbackHandle)
    FlutterFirebaseMessagingBackgroundService.setUserCallbackHandle(userCallbackHandle)
  }

  private fun deleteTokenTask(): Task<Void> {
    val taskCompletionSource = TaskCompletionSource<Void>()
    FlutterFirebasePlugin.cachedThreadPool.execute {
      try {
        Tasks.await(FirebaseMessaging.getInstance().deleteToken())
        taskCompletionSource.setResult(null)
      } catch (exception: Exception) {
        taskCompletionSource.setException(exception)
      }
    }
    return taskCompletionSource.task
  }

  private fun getTokenTask(): Task<Map<String, Any>> {
    val taskCompletionSource = TaskCompletionSource<Map<String, Any>>()
    FlutterFirebasePlugin.cachedThreadPool.execute {
      try {
        val token = Tasks.await(FirebaseMessaging.getInstance().token)
        taskCompletionSource.setResult(hashMapOf("token" to token))
      } catch (exception: Exception) {
        taskCompletionSource.setException(exception)
      }
    }
    return taskCompletionSource.task
  }

  private fun registerTask(): Task<Void> {
    val taskCompletionSource = TaskCompletionSource<Void>()
    FlutterFirebasePlugin.cachedThreadPool.execute {
      try {
        Tasks.await(FirebaseMessaging.getInstance().register())
        taskCompletionSource.setResult(null)
      } catch (exception: Exception) {
        taskCompletionSource.setException(exception)
      }
    }
    return taskCompletionSource.task
  }

  private fun unregisterTask(): Task<Void> {
    val taskCompletionSource = TaskCompletionSource<Void>()
    FlutterFirebasePlugin.cachedThreadPool.execute {
      try {
        Tasks.await(FirebaseMessaging.getInstance().unregister())
        taskCompletionSource.setResult(null)
      } catch (exception: Exception) {
        taskCompletionSource.setException(exception)
      }
    }
    return taskCompletionSource.task
  }

  private fun subscribeToTopicTask(appName: String, topic: String): Task<Void> {
    val taskCompletionSource = TaskCompletionSource<Void>()
    FlutterFirebasePlugin.cachedThreadPool.execute {
      try {
        val firebaseMessaging = messagingForApp(appName)
        Tasks.await(firebaseMessaging.subscribeToTopic(topic))
        taskCompletionSource.setResult(null)
      } catch (exception: Exception) {
        taskCompletionSource.setException(exception)
      }
    }
    return taskCompletionSource.task
  }

  private fun unsubscribeFromTopicTask(appName: String, topic: String): Task<Void> {
    val taskCompletionSource = TaskCompletionSource<Void>()
    FlutterFirebasePlugin.cachedThreadPool.execute {
      try {
        val firebaseMessaging = messagingForApp(appName)
        Tasks.await(firebaseMessaging.unsubscribeFromTopic(topic))
        taskCompletionSource.setResult(null)
      } catch (exception: Exception) {
        taskCompletionSource.setException(exception)
      }
    }
    return taskCompletionSource.task
  }

  private fun setAutoInitEnabledTask(appName: String, enabled: Boolean): Task<Map<String, Any>> {
    val taskCompletionSource = TaskCompletionSource<Map<String, Any>>()
    FlutterFirebasePlugin.cachedThreadPool.execute {
      try {
        val firebaseMessaging = messagingForApp(appName)
        firebaseMessaging.isAutoInitEnabled = enabled
        taskCompletionSource.setResult(
            hashMapOf(
                FlutterFirebaseMessagingUtils.IS_AUTO_INIT_ENABLED to
                    firebaseMessaging.isAutoInitEnabled,
            ),
        )
      } catch (exception: Exception) {
        taskCompletionSource.setException(exception)
      }
    }
    return taskCompletionSource.task
  }

  private fun setDeliveryMetricsExportToBigQueryTask(
      appName: String,
      enabled: Boolean,
  ): Task<Void> {
    val taskCompletionSource = TaskCompletionSource<Void>()
    FlutterFirebasePlugin.cachedThreadPool.execute {
      try {
        messagingForApp(appName).setDeliveryMetricsExportToBigQuery(enabled)
        taskCompletionSource.setResult(null)
      } catch (exception: Exception) {
        taskCompletionSource.setException(exception)
      }
    }
    return taskCompletionSource.task
  }

  private fun getInitialMessageTask(): Task<Map<String, Any>?> {
    val taskCompletionSource = TaskCompletionSource<Map<String, Any>?>()
    FlutterFirebasePlugin.cachedThreadPool.execute {
      try {
        val cached = initialMessage
        if (cached != null) {
          initialMessage = null
          taskCompletionSource.setResult(cached)
          return@execute
        }

        val activity = mainActivity
        if (activity == null) {
          taskCompletionSource.setResult(null)
          return@execute
        }

        val intent = activity.intent
        val extras = intent?.extras
        if (intent == null || extras == null) {
          taskCompletionSource.setResult(null)
          return@execute
        }

        val messageId = messageIdFrom(extras)
        if (messageId == null || consumedInitialMessages[messageId] != null) {
          taskCompletionSource.setResult(null)
          return@execute
        }

        val remoteMessage = FlutterFirebaseMessagingReceiver.notifications[messageId]
        val remoteMessageMap =
            if (remoteMessage != null) {
              FlutterFirebaseMessagingUtils.remoteMessageToMap(remoteMessage)
            } else {
              val stored =
                  FlutterFirebaseMessagingStore.getInstance().getFirebaseMessageMap(messageId)
              FlutterFirebaseMessagingStore.getInstance().removeFirebaseMessage(messageId)
              stored
            }

        if (remoteMessageMap == null) {
          taskCompletionSource.setResult(null)
          return@execute
        }

        consumedInitialMessages[messageId] = true
        taskCompletionSource.setResult(remoteMessageMap)
      } catch (exception: Exception) {
        taskCompletionSource.setException(exception)
      }
    }
    return taskCompletionSource.task
  }

  @RequiresApi(api = 33)
  private fun requestPermissions(): Task<Map<String, Int>> {
    val taskCompletionSource = TaskCompletionSource<Map<String, Int>>()
    FlutterFirebasePlugin.cachedThreadPool.execute {
      try {
        if (!checkPermissions()) {
          permissionManager!!.requestPermissions(
              mainActivity,
              FlutterFirebasePermissionManager.RequestPermissionsSuccessCallback { grantResult ->
                markNotificationPermissionRequested()
                val status =
                    if (grantResult == 1) {
                      AUTH_AUTHORIZED
                    } else {
                      resolveNotificationAuthorizationStatus()
                    }
                taskCompletionSource.setResult(hashMapOf("authorizationStatus" to status))
              },
          ) { errorDescription ->
            taskCompletionSource.setException(Exception(errorDescription))
          }
        } else {
          taskCompletionSource.setResult(hashMapOf("authorizationStatus" to AUTH_AUTHORIZED))
        }
      } catch (exception: Exception) {
        taskCompletionSource.setException(exception)
      }
    }
    return taskCompletionSource.task
  }

  @RequiresApi(api = 33)
  private fun checkPermissions(): Boolean {
    return ContextHolder.getApplicationContext()!!.checkSelfPermission(
        Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
  }

  private fun permissionsPreferences(): SharedPreferences {
    return ContextHolder.getApplicationContext()!!.getSharedPreferences(
        PERMISSIONS_PREFERENCES_FILE, Context.MODE_PRIVATE)
  }

  private fun markNotificationPermissionRequested() {
    permissionsPreferences().edit().putBoolean(KEY_PERMISSION_REQUESTED, true).apply()
  }

  // A denied POST_NOTIFICATIONS is the same OS state for "never asked" and "permanently denied".
  // shouldShowRequestPermissionRationale plus a record of whether we showed the prompt tells them
  // apart. There is no public API for the underlying permission flags.
  @RequiresApi(api = 33)
  private fun resolveNotificationAuthorizationStatus(): Int {
    if (checkPermissions()) {
      return AUTH_AUTHORIZED
    }

    val activity = mainActivity
    if (activity != null &&
        ActivityCompat.shouldShowRequestPermissionRationale(
            activity,
            Manifest.permission.POST_NOTIFICATIONS,
        )) {
      return AUTH_DENIED
    }

    if (!permissionsPreferences().getBoolean(KEY_PERMISSION_REQUESTED, false)) {
      return AUTH_NOT_DETERMINED
    }

    return if (mainActivity == null) AUTH_DENIED else AUTH_DENIED_PERMANENTLY
  }

  private fun getPermissions(): Task<Map<String, Int>> {
    val taskCompletionSource = TaskCompletionSource<Map<String, Int>>()
    FlutterFirebasePlugin.cachedThreadPool.execute {
      try {
        val status =
            if (Build.VERSION.SDK_INT >= 33) {
              resolveNotificationAuthorizationStatus()
            } else {
              val enabled =
                  NotificationManagerCompat.from(ContextHolder.getApplicationContext()!!)
                      .areNotificationsEnabled()
              if (enabled) AUTH_AUTHORIZED else AUTH_DENIED
            }
        taskCompletionSource.setResult(hashMapOf("authorizationStatus" to status))
      } catch (exception: Exception) {
        taskCompletionSource.setException(exception)
      }
    }
    return taskCompletionSource.task
  }

  override fun onNewIntent(intent: Intent): Boolean {
    logNotificationOpen(intent)
    return handleNotificationIntent(intent, shouldNotifyStream = true)
  }

  // The Messaging SDK only logs notification_open from FcmLifecycleCallbacks#onActivityCreated, so
  // a tap that reuses the Activity never logs it. Mirrors the SDK, including de-duplication.
  // firebase/flutterfire#17072 and firebase/firebase-android-sdk#3799.
  private fun logNotificationOpen(intent: Intent) {
    val analyticsData: Bundle?
    try {
      val extras = intent.extras ?: return
      if (!markNotificationOpenAsLogged(messageIdFrom(extras))) {
        return
      }
      analyticsData = extras.getBundle(Constants.MessageNotificationKeys.ANALYTICS_DATA)
    } catch (exception: RuntimeException) {
      // The intent can come from anywhere and may be malformed.
      Log.w(TAG, "Failed to get analytics data from notification intent extras.", exception)
      return
    }

    if (MessagingAnalytics.shouldUploadScionMetrics(analyticsData)) {
      MessagingAnalytics.logNotificationOpen(analyticsData)
    }
  }

  private fun markNotificationOpenAsLogged(messageId: String?): Boolean {
    if (messageId == null) {
      return true
    }
    if (recentlyLoggedMessageIds.contains(messageId)) {
      return false
    }
    if (recentlyLoggedMessageIds.size >= RECENTLY_LOGGED_MESSAGE_IDS_MAX_SIZE) {
      recentlyLoggedMessageIds.poll()
    }
    recentlyLoggedMessageIds.add(messageId)
    return true
  }

  private fun handleNotificationIntent(intent: Intent, shouldNotifyStream: Boolean): Boolean {
    val extras = intent.extras ?: return false
    val messageId = messageIdFrom(extras) ?: return false

    val remoteMessage = FlutterFirebaseMessagingReceiver.notifications[messageId]
    val message =
        if (remoteMessage != null) {
          FlutterFirebaseMessagingUtils.remoteMessageToMap(remoteMessage)
        } else {
          // Leave the stored copy. The user may still call getInitialMessage.
          FlutterFirebaseMessagingStore.getInstance().getFirebaseMessageMap(messageId)
        } ?: return false

    initialMessage = message
    FlutterFirebaseMessagingReceiver.notifications.remove(messageId)

    if (shouldNotifyStream) {
      openedAppEvents?.emit(message)
    }
    mainActivity?.setIntent(intent)
    return true
  }

  override fun getPluginConstantsForFirebaseApp(
      firebaseApp: FirebaseApp,
  ): Task<MutableMap<String, Any>> {
    val taskCompletionSource = TaskCompletionSource<MutableMap<String, Any>>()
    FlutterFirebasePlugin.cachedThreadPool.execute {
      try {
        val constants = HashMap<String, Any>()
        if (firebaseApp.name == "[DEFAULT]") {
          constants["AUTO_INIT_ENABLED"] = FirebaseMessaging.getInstance().isAutoInitEnabled
        }
        taskCompletionSource.setResult(constants)
      } catch (exception: Exception) {
        taskCompletionSource.setException(exception)
      }
    }
    return taskCompletionSource.task
  }

  override fun didReinitializeFirebaseCore(): Task<Void> {
    val taskCompletionSource = TaskCompletionSource<Void>()
    FlutterFirebasePlugin.cachedThreadPool.execute { taskCompletionSource.setResult(null) }
    return taskCompletionSource.task
  }

  // arguments.get("appName") is accepted for multi-app support later. Today every call uses the
  // default FirebaseMessaging instance, matching the previous method channel.
  private fun messagingForApp(@Suppress("UNUSED_PARAMETER") appName: String): FirebaseMessaging {
    return FirebaseMessaging.getInstance()
  }

  private class EarlyEventChannel(
      messenger: BinaryMessenger,
      name: String,
  ) {
    private val channel = EventChannel(messenger, name)
    private val pending = ArrayDeque<Any>(EARLY_EVENT_CAPACITY)
    private var sink: EventChannel.EventSink? = null

    init {
      channel.setStreamHandler(
          object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
              sink = events
              while (pending.isNotEmpty()) {
                events.success(pending.removeFirst())
              }
            }

            override fun onCancel(arguments: Any?) {
              sink = null
            }
          },
      )
    }

    fun emit(event: Any) {
      val current = sink
      if (current != null) {
        current.success(event)
      } else {
        if (pending.size >= EARLY_EVENT_CAPACITY) {
          pending.removeFirst()
        }
        pending.addLast(event)
      }
    }

    fun dispose() {
      channel.setStreamHandler(null)
      sink = null
    }
  }

  companion object {
    private const val TAG = "FLTFireMsgPlugin"
    private const val EARLY_EVENT_CAPACITY = 64
    private const val RECENTLY_LOGGED_MESSAGE_IDS_MAX_SIZE = 10
    private const val LEGACY_CHANNEL_NAME = "plugins.flutter.io/firebase_messaging"
    const val ON_MESSAGE_CHANNEL = "plugins.flutter.io/firebase_messaging/onMessage"
    const val ON_MESSAGE_OPENED_APP_CHANNEL =
        "plugins.flutter.io/firebase_messaging/onMessageOpenedApp"
    const val ON_TOKEN_REFRESH_CHANNEL = "plugins.flutter.io/firebase_messaging/onTokenRefresh"
    const val ON_REGISTERED_CHANNEL = "plugins.flutter.io/firebase_messaging/onRegistered"
    const val ON_UNREGISTERED_CHANNEL = "plugins.flutter.io/firebase_messaging/onUnregistered"

    private const val AUTH_NOT_DETERMINED = -1
    private const val AUTH_DENIED = 0
    private const val AUTH_AUTHORIZED = 1
    private const val AUTH_DENIED_PERMANENTLY = 3
    private const val PERMISSIONS_PREFERENCES_FILE =
        "io.flutter.plugins.firebase.messaging.permissions"
    private const val KEY_PERMISSION_REQUESTED = "notification_permission_requested"

    private suspend fun awaitVoid(task: Task<*>) {
      suspendCancellableCoroutine { continuation ->
        task.addOnCompleteListener { completed ->
          if (!continuation.isActive) {
            return@addOnCompleteListener
          }
          if (completed.isSuccessful) {
            continuation.resume(Unit)
          } else {
            continuation.resumeWithException(flutterError(completed.exception))
          }
        }
      }
    }

    private suspend fun <T> awaitTask(task: Task<T>): T {
      return suspendCancellableCoroutine { continuation ->
        task.addOnCompleteListener { completed ->
          if (!continuation.isActive) {
            return@addOnCompleteListener
          }
          if (completed.isSuccessful) {
            @Suppress("UNCHECKED_CAST") continuation.resume(completed.result as T)
          } else {
            continuation.resumeWithException(flutterError(completed.exception))
          }
        }
      }
    }

    private fun flutterError(exception: Exception?): FlutterError {
      return FlutterError("firebase_messaging", exception?.message, exceptionDetails(exception))
    }

    private fun exceptionDetails(exception: Exception?): Map<String, Any> {
      val details = HashMap<String, Any>()
      details["code"] = "unknown"
      details["message"] = exception?.message ?: "An unknown error has occurred."
      return details
    }

    private fun messageIdFrom(extras: Bundle): String? {
      return extras.getString("google.message_id") ?: extras.getString("message_id")
    }

    private fun settingsFromMap(permissions: Map<String, Int>): FcmNotificationSettings {
      return FcmNotificationSettings(
          authorizationStatus = permissions["authorizationStatus"]?.toLong(),
      )
    }

    private fun mapToRemoteMessage(map: Map<String, Any?>): FcmRemoteMessage {
      return FcmRemoteMessage(
          senderId = map["senderId"] as? String,
          category = map["category"] as? String,
          actionIdentifier = map["actionIdentifier"] as? String,
          collapseKey = map["collapseKey"] as? String,
          contentAvailable = map["contentAvailable"] as? Boolean,
          data = stringMap(map["data"]),
          from = map["from"] as? String,
          messageId = map["messageId"]?.toString(),
          messageType = map["messageType"] as? String,
          mutableContent = map["mutableContent"] as? Boolean,
          notification = (map["notification"] as? Map<*, *>)?.let { mapToNotification(it) },
          sentTime = longValue(map["sentTime"]),
          threadId = map["threadId"] as? String,
          ttl = longValue(map["ttl"]),
      )
    }

    private fun mapToNotification(map: Map<*, *>): FcmRemoteNotification {
      return FcmRemoteNotification(
          android = (map["android"] as? Map<*, *>)?.let { mapToAndroidNotification(it) },
          apple = (map["apple"] as? Map<*, *>)?.let { mapToAppleNotification(it) },
          web = (map["web"] as? Map<*, *>)?.let { mapToWebNotification(it) },
          title = map["title"] as? String,
          titleLocArgs = stringList(map["titleLocArgs"]),
          titleLocKey = map["titleLocKey"] as? String,
          body = map["body"] as? String,
          bodyLocArgs = stringList(map["bodyLocArgs"]),
          bodyLocKey = map["bodyLocKey"] as? String,
      )
    }

    private fun mapToAndroidNotification(map: Map<*, *>): FcmAndroidNotification {
      return FcmAndroidNotification(
          channelId = map["channelId"] as? String,
          clickAction = map["clickAction"] as? String,
          color = map["color"] as? String,
          count = longValue(map["count"]),
          imageUrl = map["imageUrl"] as? String,
          link = map["link"] as? String,
          priority = longValue(map["priority"]),
          smallIcon = map["smallIcon"] as? String,
          sound = map["sound"] as? String,
          ticker = map["ticker"] as? String,
          tag = map["tag"] as? String,
          visibility = longValue(map["visibility"]),
      )
    }

    private fun mapToAppleNotification(map: Map<*, *>): FcmAppleNotification {
      return FcmAppleNotification(
          badge = map["badge"] as? String,
          sound = (map["sound"] as? Map<*, *>)?.let { mapToAppleSound(it) },
          imageUrl = map["imageUrl"] as? String,
          subtitle = map["subtitle"] as? String,
          subtitleLocArgs = stringList(map["subtitleLocArgs"]),
          subtitleLocKey = map["subtitleLocKey"] as? String,
      )
    }

    private fun mapToAppleSound(map: Map<*, *>): FcmAppleNotificationSound {
      return FcmAppleNotificationSound(
          critical = map["critical"] as? Boolean,
          name = map["name"] as? String,
          volume = (map["volume"] as? Number)?.toDouble(),
      )
    }

    private fun mapToWebNotification(map: Map<*, *>): FcmWebNotification {
      return FcmWebNotification(
          analyticsLabel = map["analyticsLabel"] as? String,
          image = map["image"] as? String,
          link = map["link"] as? String,
      )
    }

    private fun stringMap(value: Any?): Map<String?, String?>? {
      val map = value as? Map<*, *> ?: return null
      return map.entries.associate { entry -> entry.key as String? to entry.value as? String }
    }

    private fun stringList(value: Any?): List<String?>? {
      val list = value as? List<*> ?: return null
      return list.map { it as? String }
    }

    private fun longValue(value: Any?): Long? {
      return (value as? Number)?.toLong()
    }
  }
}
