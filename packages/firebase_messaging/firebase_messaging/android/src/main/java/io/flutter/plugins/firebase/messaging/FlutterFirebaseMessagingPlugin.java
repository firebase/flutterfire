// Copyright 2020 The Chromium Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.firebase.messaging;

import static io.flutter.plugins.firebase.core.FlutterFirebasePluginRegistry.registerPlugin;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.Bundle;
import android.util.Log;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.annotation.RequiresApi;
import androidx.annotation.VisibleForTesting;
import androidx.core.app.ActivityCompat;
import androidx.core.app.NotificationManagerCompat;
import androidx.lifecycle.LiveData;
import androidx.lifecycle.Observer;
import com.google.android.gms.tasks.Task;
import com.google.android.gms.tasks.TaskCompletionSource;
import com.google.android.gms.tasks.Tasks;
import com.google.firebase.FirebaseApp;
import com.google.firebase.messaging.Constants;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.MessagingAnalytics;
import com.google.firebase.messaging.RemoteMessage;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;
import io.flutter.plugin.common.PluginRegistry.NewIntentListener;
import io.flutter.plugins.firebase.core.FlutterFirebasePlugin;
import java.util.ArrayDeque;
import java.util.HashMap;
import java.util.Map;
import java.util.Objects;
import java.util.Queue;

/** FlutterFirebaseMessagingPlugin */
public class FlutterFirebaseMessagingPlugin
    implements FlutterFirebasePlugin,
        MethodCallHandler,
        NewIntentListener,
        FlutterPlugin,
        ActivityAware {

  private static final String TAG = "FLTFireMsgPlugin";

  /** Manifest meta-data key that makes the app register with the installation ID. */
  @VisibleForTesting
  static final String INSTALLATION_ID_ENABLED_KEY = "firebase_messaging_installation_id_enabled";

  // Guards the three cached token fields below.
  private static final Object cachedTokenLock = new Object();
  // The last FCM token this process has seen, or null when it has seen none.
  private static String cachedToken;
  // Whether loadCachedToken is reading the token from the SDK.
  private static boolean loadingCachedToken;
  // Whether cachedToken was set during that read, which makes the read's result out of date.
  private static boolean cachedTokenSetWhileLoading;
  // The installation ID manifest flag, read once. Null until it has been read.
  private static volatile Boolean cachedInstallationIdEnabled;

  // Messages sent to Dart before it has set up its handler on the channel, e.g. the token or a
  // message received while the engine starts. Flutter only keeps one by default.
  private static final int CHANNEL_BUFFER_SIZE = 64;

  /** Mirrors the de-duplication window the Messaging SDK keeps in FcmLifecycleCallbacks. */
  private static final int RECENTLY_LOGGED_MESSAGE_IDS_MAX_SIZE = 10;

  private final HashMap<String, Boolean> consumedInitialMessages = new HashMap<>();
  private final Queue<String> recentlyLoggedMessageIds =
      new ArrayDeque<>(RECENTLY_LOGGED_MESSAGE_IDS_MAX_SIZE);
  private MethodChannel channel;
  private Activity mainActivity;

  private final FlutterFirebaseRemoteMessageDispatcher remoteMessageDispatcher =
      FlutterFirebaseRemoteMessageDispatcher.getInstance();
  private FlutterFirebaseRemoteMessageDispatcher.Listener remoteMessageListener;
  private boolean listeningToForegroundMessages = false;
  private final LiveData<String> liveDataToken = FlutterFirebaseTokenLiveData.getInstance();
  private Observer<String> tokenObserver;
  private final LiveData<String> liveDataRegistered =
      FlutterFirebaseRegisteredLiveData.getInstance();
  private Observer<String> registeredObserver;
  private final LiveData<String> liveDataUnregistered =
      FlutterFirebaseUnregisteredLiveData.getInstance();
  private Observer<String> unregisteredObserver;

  // Kept as the map sent to Dart: a message restored from the store cannot be rebuilt as a
  // RemoteMessage without losing fields such as from, sentTime and the notification.
  private Map<String, Object> initialMessage;

  FlutterFirebasePermissionManager permissionManager;

  // Sends a message to Dart. Messages sent before Dart has set up its handler on the channel wait
  // in a buffer that only keeps one by default, so it is enlarged with every message rather than
  // once at registration: engines created with `new FlutterEngine(...)` register plugins before
  // they run Dart, and Flutter drops messages until then, and a hot restart resets the buffers.
  private void invokeDartMethod(String method, Object arguments) {
    channel.resizeChannelBuffer(CHANNEL_BUFFER_SIZE);
    channel.invokeMethod(method, arguments);
  }

  private void initInstance(BinaryMessenger messenger) {
    String channelName = "plugins.flutter.io/firebase_messaging";
    channel = new MethodChannel(messenger, channelName);
    channel.setMethodCallHandler(this);
    permissionManager = new FlutterFirebasePermissionManager();

    remoteMessageListener =
        remoteMessage -> {
          Map<String, Object> content =
              FlutterFirebaseMessagingUtils.remoteMessageToMap(remoteMessage);
          invokeDartMethod("Messaging#onMessage", content);
        };
    tokenObserver = token -> invokeDartMethod("Messaging#onTokenRefresh", token);
    registeredObserver = fid -> invokeDartMethod("Messaging#onRegistered", fid);
    unregisteredObserver = fid -> invokeDartMethod("Messaging#onUnregistered", fid);
    // We remove these observers in the onDetachedFromEngine method. Using "observeForever()"
    // allows us to use without a LifecycleOwner.
    liveDataToken.observeForever(tokenObserver);
    liveDataRegistered.observeForever(registeredObserver);
    liveDataUnregistered.observeForever(unregisteredObserver);

    registerPlugin(channelName, this);
  }

  @Override
  public void onAttachedToEngine(FlutterPluginBinding binding) {
    ContextHolder.setApplicationContext(binding.getApplicationContext());
    initInstance(binding.getBinaryMessenger());
    loadCachedToken(/* onlyIfAutoInitEnabled= */ true);
  }

  @Override
  public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
    liveDataToken.removeObserver(tokenObserver);
    remoteMessageDispatcher.removeListener(remoteMessageListener);
    listeningToForegroundMessages = false;
    liveDataRegistered.removeObserver(registeredObserver);
    liveDataUnregistered.removeObserver(unregisteredObserver);
  }

  @Override
  public void onAttachedToActivity(ActivityPluginBinding binding) {
    binding.addOnNewIntentListener(this);
    binding.addRequestPermissionsResultListener(permissionManager);
    this.mainActivity = binding.getActivity();
    if (mainActivity.getIntent() != null && mainActivity.getIntent().getExtras() != null) {
      if ((mainActivity.getIntent().getFlags() & Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY)
          != Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) {
        // The notification tap created this Activity, so the Messaging SDK has already logged
        // `notification_open` from FcmLifecycleCallbacks#onActivityCreated. Handle the intent
        // without logging it a second time.
        // Terminated launch: getInitialMessage() owns this tap. Do not also fire
        // onMessageOpenedApp (firebase/flutterfire#18661).
        handleNotificationIntent(mainActivity.getIntent(), /* shouldNotifyStream= */ false);
      }
    }
  }

  @Override
  public void onDetachedFromActivityForConfigChanges() {
    this.mainActivity = null;
  }

  @Override
  public void onReattachedToActivityForConfigChanges(ActivityPluginBinding binding) {
    binding.addOnNewIntentListener(this);
    this.mainActivity = binding.getActivity();
  }

  @Override
  public void onDetachedFromActivity() {
    this.mainActivity = null;
  }

  static void cacheToken(@Nullable String token) {
    synchronized (cachedTokenLock) {
      cachedToken = token;
      cachedTokenSetWhileLoading = true;
    }
  }

  @Nullable
  private static String cachedToken() {
    synchronized (cachedTokenLock) {
      return cachedToken;
    }
  }

  @VisibleForTesting
  static void resetCachedTokenStateForTesting() {
    synchronized (cachedTokenLock) {
      cachedToken = null;
      loadingCachedToken = false;
      cachedTokenSetWhileLoading = true;
    }
    cachedInstallationIdEnabled = null;
  }

  @VisibleForTesting
  static boolean isLoadingCachedTokenForTesting() {
    synchronized (cachedTokenLock) {
      return loadingCachedToken;
    }
  }

  private boolean isInstallationIdEnabled() {
    Boolean cached = cachedInstallationIdEnabled;
    if (cached != null) {
      return cached;
    }
    Context context = ContextHolder.getApplicationContext();
    if (context == null) {
      return false;
    }
    boolean enabled = installationIdEnabled(context);
    cachedInstallationIdEnabled = enabled;
    return enabled;
  }

  // Fills cachedToken from the SDK on another thread. Nobody waits for it. getToken() registers
  // the app when no token is stored, so the read at engine start passes onlyIfAutoInitEnabled.
  private void loadCachedToken(boolean onlyIfAutoInitEnabled) {
    if (isInstallationIdEnabled()) {
      return;
    }
    synchronized (cachedTokenLock) {
      if (loadingCachedToken) {
        return;
      }
      loadingCachedToken = true;
      cachedTokenSetWhileLoading = false;
    }
    cachedThreadPool.execute(
        () -> {
          String token = null;
          boolean tokenRead = false;
          try {
            FirebaseMessaging messaging = FirebaseMessaging.getInstance();
            if (!onlyIfAutoInitEnabled || messaging.isAutoInitEnabled()) {
              token = Tasks.await(messaging.getToken());
              tokenRead = true;
            }
          } catch (Exception e) {
            // No token yet. onNewToken fills it in when one arrives.
          } finally {
            synchronized (cachedTokenLock) {
              if (tokenRead && !cachedTokenSetWhileLoading) {
                cachedToken = token;
              }
              loadingCachedToken = false;
            }
          }
        });
  }

  private Task<Void> deleteToken() {
    TaskCompletionSource<Void> taskCompletionSource = new TaskCompletionSource<>();

    cachedThreadPool.execute(
        () -> {
          try {
            Tasks.await(FirebaseMessaging.getInstance().deleteToken());
            cacheToken(null);
            taskCompletionSource.setResult(null);
          } catch (Exception e) {
            taskCompletionSource.setException(e);
          }
        });

    return taskCompletionSource.getTask();
  }

  private Task<Map<String, Object>> getToken() {
    TaskCompletionSource<Map<String, Object>> taskCompletionSource = new TaskCompletionSource<>();

    cachedThreadPool.execute(
        () -> {
          try {
            String token = Tasks.await(FirebaseMessaging.getInstance().getToken());
            cacheToken(token);
            taskCompletionSource.setResult(
                new HashMap<String, Object>() {
                  {
                    put("token", token);
                  }
                });
          } catch (Exception e) {
            taskCompletionSource.setException(e);
          }
        });

    return taskCompletionSource.getTask();
  }

  private Task<Map<String, Object>> getCachedToken() {
    // Answers at once with the last token this process has seen, or null. When none has been
    // seen, starts a read for later calls. With firebase_messaging_installation_id_enabled set,
    // FirebaseMessaging.getToken() fails, so the answer is null and no read is started. Never
    // asks for notification permission.
    Map<String, Object> result = new HashMap<>();
    if (isInstallationIdEnabled()) {
      result.put("token", null);
      return Tasks.forResult(result);
    }
    if (cachedToken() == null) {
      loadCachedToken(/* onlyIfAutoInitEnabled= */ false);
    }
    result.put("token", cachedToken());
    return Tasks.forResult(result);
  }

  /** Whether the manifest enables the installation ID; a manifest that can't be read doesn't. */
  @VisibleForTesting
  static boolean installationIdEnabled(@Nullable Context context) {
    if (context == null) {
      return false;
    }
    try {
      ApplicationInfo info =
          context
              .getPackageManager()
              .getApplicationInfo(context.getPackageName(), PackageManager.GET_META_DATA);
      return info.metaData != null && info.metaData.getBoolean(INSTALLATION_ID_ENABLED_KEY, false);
    } catch (PackageManager.NameNotFoundException exception) {
      Log.w(
          TAG, "Could not read " + INSTALLATION_ID_ENABLED_KEY + " from the manifest.", exception);
      return false;
    }
  }

  private Task<Void> register() {
    TaskCompletionSource<Void> taskCompletionSource = new TaskCompletionSource<>();

    cachedThreadPool.execute(
        () -> {
          try {
            Tasks.await(FirebaseMessaging.getInstance().register());
            taskCompletionSource.setResult(null);
          } catch (Exception e) {
            taskCompletionSource.setException(e);
          }
        });

    return taskCompletionSource.getTask();
  }

  private Task<Void> unregister() {
    TaskCompletionSource<Void> taskCompletionSource = new TaskCompletionSource<>();

    cachedThreadPool.execute(
        () -> {
          try {
            Tasks.await(FirebaseMessaging.getInstance().unregister());
            taskCompletionSource.setResult(null);
          } catch (Exception e) {
            taskCompletionSource.setException(e);
          }
        });

    return taskCompletionSource.getTask();
  }

  private Task<Void> subscribeToTopic(Map<String, Object> arguments) {
    TaskCompletionSource<Void> taskCompletionSource = new TaskCompletionSource<>();

    cachedThreadPool.execute(
        () -> {
          try {
            FirebaseMessaging firebaseMessaging =
                FlutterFirebaseMessagingUtils.getFirebaseMessagingForArguments(arguments);
            String topic = (String) Objects.requireNonNull(arguments.get("topic"));
            Tasks.await(firebaseMessaging.subscribeToTopic(topic));
            taskCompletionSource.setResult(null);
          } catch (Exception e) {
            taskCompletionSource.setException(e);
          }
        });

    return taskCompletionSource.getTask();
  }

  private Task<Void> unsubscribeFromTopic(Map<String, Object> arguments) {
    TaskCompletionSource<Void> taskCompletionSource = new TaskCompletionSource<>();

    cachedThreadPool.execute(
        () -> {
          try {
            FirebaseMessaging firebaseMessaging =
                FlutterFirebaseMessagingUtils.getFirebaseMessagingForArguments(arguments);
            String topic = (String) Objects.requireNonNull(arguments.get("topic"));
            Tasks.await(firebaseMessaging.unsubscribeFromTopic(topic));
            taskCompletionSource.setResult(null);
          } catch (Exception e) {
            taskCompletionSource.setException(e);
          }
        });

    return taskCompletionSource.getTask();
  }

  // This API will be removed in a future release. Slated to be removed by June 2024 by Firebase.
  // https://firebase.google.com/docs/reference/android/com/google/firebase/messaging/FirebaseMessaging#send
  @SuppressWarnings("deprecation")
  private Task<Void> sendMessage(Map<String, Object> arguments) {
    TaskCompletionSource<Void> taskCompletionSource = new TaskCompletionSource<>();

    cachedThreadPool.execute(
        () -> {
          try {
            FirebaseMessaging firebaseMessaging =
                FlutterFirebaseMessagingUtils.getFirebaseMessagingForArguments(arguments);
            RemoteMessage remoteMessage =
                FlutterFirebaseMessagingUtils.getRemoteMessageForArguments(arguments);
            firebaseMessaging.send(remoteMessage);
            taskCompletionSource.setResult(null);
          } catch (Exception e) {
            taskCompletionSource.setException(e);
          }
        });

    return taskCompletionSource.getTask();
  }

  private Task<Map<String, Object>> setAutoInitEnabled(Map<String, Object> arguments) {
    TaskCompletionSource<Map<String, Object>> taskCompletionSource = new TaskCompletionSource<>();

    cachedThreadPool.execute(
        () -> {
          try {
            FirebaseMessaging firebaseMessaging =
                FlutterFirebaseMessagingUtils.getFirebaseMessagingForArguments(arguments);
            Boolean enabled = (Boolean) Objects.requireNonNull(arguments.get("enabled"));
            firebaseMessaging.setAutoInitEnabled(enabled);
            taskCompletionSource.setResult(
                new HashMap<String, Object>() {
                  {
                    put(
                        FlutterFirebaseMessagingUtils.IS_AUTO_INIT_ENABLED,
                        firebaseMessaging.isAutoInitEnabled());
                  }
                });
          } catch (Exception e) {
            taskCompletionSource.setException(e);
          }
        });

    return taskCompletionSource.getTask();
  }

  private Task<Void> setDeliveryMetricsExportToBigQuery(Map<String, Object> arguments) {
    TaskCompletionSource<Void> taskCompletionSource = new TaskCompletionSource<>();

    cachedThreadPool.execute(
        () -> {
          try {
            FirebaseMessaging firebaseMessaging =
                FlutterFirebaseMessagingUtils.getFirebaseMessagingForArguments(arguments);
            Boolean enabled = (Boolean) Objects.requireNonNull(arguments.get("enabled"));
            firebaseMessaging.setDeliveryMetricsExportToBigQuery(enabled);
            taskCompletionSource.setResult(null);
          } catch (Exception e) {
            taskCompletionSource.setException(e);
          }
        });

    return taskCompletionSource.getTask();
  }

  private Task<Map<String, Object>> getInitialMessage() {
    TaskCompletionSource<Map<String, Object>> taskCompletionSource = new TaskCompletionSource<>();

    cachedThreadPool.execute(
        () -> {
          try {
            if (initialMessage != null) {
              taskCompletionSource.setResult(initialMessage);
              initialMessage = null;
              return;
            }

            if (mainActivity == null) {
              taskCompletionSource.setResult(null);
              return;
            }

            Intent intent = mainActivity.getIntent();

            if (intent == null || intent.getExtras() == null) {
              taskCompletionSource.setResult(null);
              return;
            }

            // Remote Message ID can be either one of the following...
            String messageId = intent.getExtras().getString("google.message_id");
            if (messageId == null) messageId = intent.getExtras().getString("message_id");

            // We only want to handle non-consumed initial messages.
            if (messageId == null || consumedInitialMessages.get(messageId) != null) {
              taskCompletionSource.setResult(null);
              return;
            }

            RemoteMessage remoteMessage =
                FlutterFirebaseMessagingReceiver.notifications.get(messageId);
            Map<String, Object> remoteMessageMap;

            if (remoteMessage != null) {
              remoteMessageMap = FlutterFirebaseMessagingUtils.remoteMessageToMap(remoteMessage);
            } else {
              // If we can't find a copy of the remote message in memory then check from our
              // persisted store.
              remoteMessageMap =
                  FlutterFirebaseMessagingStore.getInstance().getFirebaseMessageMap(messageId);
              FlutterFirebaseMessagingStore.getInstance().removeFirebaseMessage(messageId);
            }

            if (remoteMessageMap == null) {
              taskCompletionSource.setResult(null);
              return;
            }

            consumedInitialMessages.put(messageId, true);

            taskCompletionSource.setResult(remoteMessageMap);

          } catch (Exception e) {
            taskCompletionSource.setException(e);
          }
        });

    return taskCompletionSource.getTask();
  }

  // Wire values for Dart AuthorizationStatus (see convertToAuthorizationStatus).
  private static final int AUTH_NOT_DETERMINED = -1;
  private static final int AUTH_DENIED = 0;
  private static final int AUTH_AUTHORIZED = 1;
  private static final int AUTH_DENIED_PERMANENTLY = 3;

  private static final String PERMISSIONS_PREFERENCES_FILE =
      "io.flutter.plugins.firebase.messaging.permissions";
  private static final String KEY_PERMISSION_REQUESTED = "notification_permission_requested";

  @RequiresApi(api = 33)
  private Task<Map<String, Integer>> requestPermissions() {
    TaskCompletionSource<Map<String, Integer>> taskCompletionSource = new TaskCompletionSource<>();
    cachedThreadPool.execute(
        () -> {
          final Map<String, Integer> permissions = new HashMap<>();
          try {
            final boolean areNotificationsEnabled = checkPermissions();

            if (!areNotificationsEnabled) {
              permissionManager.requestPermissions(
                  mainActivity,
                  (grantResult) -> {
                    // Record that the OS has now asked the user, so a later
                    // getNotificationSettings() can tell a permanent denial apart from
                    // "never asked".
                    markNotificationPermissionRequested();
                    // After the OS dialog, resolve the full status (soft vs permanent deny)
                    // instead of returning only the raw grant result.
                    int status =
                        grantResult == 1
                            ? AUTH_AUTHORIZED
                            : resolveNotificationAuthorizationStatus();
                    permissions.put("authorizationStatus", status);
                    taskCompletionSource.setResult(permissions);
                  },
                  (String errorDescription) ->
                      taskCompletionSource.setException(new Exception(errorDescription)));
            } else {
              permissions.put("authorizationStatus", AUTH_AUTHORIZED);
              taskCompletionSource.setResult(permissions);
            }

          } catch (Exception e) {
            taskCompletionSource.setException(e);
          }
        });

    return taskCompletionSource.getTask();
  }

  @RequiresApi(api = 33)
  private Boolean checkPermissions() {
    return ContextHolder.getApplicationContext()
            .checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
        == PackageManager.PERMISSION_GRANTED;
  }

  private SharedPreferences getPermissionsPreferences() {
    return ContextHolder.getApplicationContext()
        .getSharedPreferences(PERMISSIONS_PREFERENCES_FILE, Context.MODE_PRIVATE);
  }

  private void markNotificationPermissionRequested() {
    getPermissionsPreferences().edit().putBoolean(KEY_PERMISSION_REQUESTED, true).apply();
  }

  /**
   * Resolves Android 13+ notification permission into Dart authorization codes.
   *
   * <p>A denied {@code POST_NOTIFICATIONS} is ambiguous: Android reports the same state for "never
   * asked" and "permanently denied", and it exposes no public API for reading the underlying
   * permission flags. {@link ActivityCompat#shouldShowRequestPermissionRationale} combined with a
   * SharedPreferences record of whether we ever showed the prompt breaks the tie. This mirrors how
   * {@code permission_handler} solves the same problem.
   *
   * <ul>
   *   <li>granted → authorized (1)
   *   <li>never asked → notDetermined (-1)
   *   <li>soft deny (rationale can be shown) → denied (0)
   *   <li>asked before, no rationale → deniedPermanently (3)
   * </ul>
   *
   * <p>Known limitation: if another plugin requested {@code POST_NOTIFICATIONS} and the user denied
   * it permanently, we have no record of the prompt and report notDetermined. Calling {@link
   * #requestPermissions()} in that state is a no-op that resolves to the correct status.
   */
  @RequiresApi(api = 33)
  private int resolveNotificationAuthorizationStatus() {
    if (checkPermissions()) {
      return AUTH_AUTHORIZED;
    }

    if (mainActivity != null
        && ActivityCompat.shouldShowRequestPermissionRationale(
            mainActivity, Manifest.permission.POST_NOTIFICATIONS)) {
      // Denied at least once, but the OS will still show another prompt.
      return AUTH_DENIED;
    }

    if (!getPermissionsPreferences().getBoolean(KEY_PERMISSION_REQUESTED, false)) {
      return AUTH_NOT_DETERMINED;
    }

    // Asked before and no rationale is available. Without an Activity we cannot call
    // shouldShowRequestPermissionRationale at all, so report the softer status and let
    // callers retry once an Activity is attached.
    return mainActivity == null ? AUTH_DENIED : AUTH_DENIED_PERMANENTLY;
  }

  private Task<Map<String, Integer>> getPermissions() {
    TaskCompletionSource<Map<String, Integer>> taskCompletionSource = new TaskCompletionSource<>();

    cachedThreadPool.execute(
        () -> {
          try {
            final Map<String, Integer> permissions = new HashMap<>();
            if (Build.VERSION.SDK_INT >= 33) {
              permissions.put("authorizationStatus", resolveNotificationAuthorizationStatus());
            } else {
              final boolean areNotificationsEnabled =
                  NotificationManagerCompat.from(ContextHolder.getApplicationContext())
                      .areNotificationsEnabled();
              permissions.put(
                  "authorizationStatus", areNotificationsEnabled ? AUTH_AUTHORIZED : AUTH_DENIED);
            }
            taskCompletionSource.setResult(permissions);
          } catch (Exception e) {
            taskCompletionSource.setException(e);
          }
        });

    return taskCompletionSource.getTask();
  }

  @Override
  public void onMethodCall(final MethodCall call, @NonNull final Result result) {
    Task<?> methodCallTask;

    switch (call.method) {
      // This message is sent when the Dart side of this plugin registers a background
      // message handler. We persist the callback handles to SharedPreferences so
      // the background service can start the isolate later when a message arrives.
      case "Messaging#startBackgroundIsolate":
        @SuppressWarnings("unchecked")
        Map<String, Object> arguments = ((Map<String, Object>) call.arguments);

        long pluginCallbackHandle;
        long userCallbackHandle;

        Object arg1 = arguments.get("pluginCallbackHandle");
        Object arg2 = arguments.get("userCallbackHandle");

        if (arg1 instanceof Long) {
          pluginCallbackHandle = (Long) arg1;
        } else if (arg1 instanceof Integer) {
          pluginCallbackHandle = Long.valueOf((Integer) arg1);
        } else {
          throw new IllegalArgumentException(
              "Expected 'Long' or 'Integer' type for 'pluginCallbackHandle'.");
        }

        if (arg2 instanceof Long) {
          userCallbackHandle = (Long) arg2;
        } else if (arg2 instanceof Integer) {
          userCallbackHandle = Long.valueOf((Integer) arg2);
        } else {
          throw new IllegalArgumentException(
              "Expected 'Long' or 'Integer' type for 'userCallbackHandle'.");
        }

        // Only save the callback handles to SharedPreferences. Don't start the
        // background isolate here — it will be started lazily in
        // FlutterFirebaseMessagingBackgroundService.onCreate() when a background
        // message actually arrives and the service is started. Starting it eagerly
        // caused a duplicate Dart main() to appear in the call stack (#17163).
        FlutterFirebaseMessagingBackgroundService.setCallbackDispatcher(pluginCallbackHandle);
        FlutterFirebaseMessagingBackgroundService.setUserCallbackHandle(userCallbackHandle);
        methodCallTask = Tasks.forResult(null);
        break;
      // Sent when Dart starts and stops listening to onMessage. Foreground messages are only sent
      // to the engines that listen: the messages received while none does are kept until one
      // does, and engines that never listen (the background engine) get none.
      case "Messaging#startForegroundMessages":
        if (!listeningToForegroundMessages) {
          listeningToForegroundMessages = true;
          remoteMessageDispatcher.addListener(remoteMessageListener);
        }
        methodCallTask = Tasks.forResult(null);
        break;
      case "Messaging#stopForegroundMessages":
        listeningToForegroundMessages = false;
        remoteMessageDispatcher.removeListener(remoteMessageListener);
        methodCallTask = Tasks.forResult(null);
        break;
      case "Messaging#getInitialMessage":
        methodCallTask = getInitialMessage();
        break;
      case "Messaging#deleteToken":
        methodCallTask = deleteToken();
        break;
      case "Messaging#getToken":
        methodCallTask = getToken();
        break;
      case "Messaging#getCachedToken":
        methodCallTask = getCachedToken();
        break;
      case "Messaging#register":
        methodCallTask = register();
        break;
      case "Messaging#unregister":
        methodCallTask = unregister();
        break;
      case "Messaging#subscribeToTopic":
        methodCallTask = subscribeToTopic(call.arguments());
        break;
      case "Messaging#unsubscribeFromTopic":
        methodCallTask = unsubscribeFromTopic(call.arguments());
        break;
      case "Messaging#sendMessage":
        methodCallTask = sendMessage(call.arguments());
        break;
      case "Messaging#setAutoInitEnabled":
        methodCallTask = setAutoInitEnabled(call.arguments());
        break;
      case "Messaging#setDeliveryMetricsExportToBigQuery":
        methodCallTask = setDeliveryMetricsExportToBigQuery(call.arguments());
        break;
      case "Messaging#requestPermission":
        if (Build.VERSION.SDK_INT >= 33) {
          // Android version >= Android 13 requires user input if notification permission not
          // set/granted
          methodCallTask = requestPermissions();
        } else {
          // Android version < Android 13 doesn't require asking for runtime permissions.
          methodCallTask = getPermissions();
        }
        break;
      case "Messaging#getNotificationSettings":
        methodCallTask = getPermissions();
        break;
      default:
        result.notImplemented();
        return;
    }

    methodCallTask.addOnCompleteListener(
        task -> {
          if (task.isSuccessful()) {
            result.success(task.getResult());
          } else {
            Exception exception = task.getException();
            result.error(
                "firebase_messaging",
                exception != null ? exception.getMessage() : null,
                getExceptionDetails(exception));
          }
        });
  }

  private Map<String, Object> getExceptionDetails(@Nullable Exception exception) {
    Map<String, Object> details = new HashMap<>();
    details.put("code", "unknown");
    if (exception != null) {
      details.put("message", exception.getMessage());
    } else {
      details.put("message", "An unknown error has occurred.");
    }

    return details;
  }

  @Override
  public boolean onNewIntent(@NonNull Intent intent) {
    // The Activity already existed, so the Messaging SDK never ran
    // FcmLifecycleCallbacks#onActivityCreated for this intent and `notification_open` was not
    // logged. Log it here before handling the intent.
    logNotificationOpen(intent);
    // Background resume: onMessageOpenedApp owns this tap.
    return handleNotificationIntent(intent, /* shouldNotifyStream= */ true);
  }

  /**
   * Logs the Analytics {@code notification_open} event for a notification tap that did not create
   * the Activity.
   *
   * <p>The Messaging SDK only logs this event from {@code FcmLifecycleCallbacks#onActivityCreated},
   * so it is missed whenever the app was merely backgrounded (for example with the Home button) and
   * the Activity is reused. See firebase/flutterfire#17072 and firebase/firebase-android-sdk#3799.
   *
   * <p>This mirrors the SDK's own implementation, including de-duplication by message id, so a
   * message is never counted twice.
   */
  private void logNotificationOpen(@NonNull Intent intent) {
    Bundle analyticsData;
    try {
      Bundle extras = intent.getExtras();
      if (extras == null) {
        return;
      }

      if (!markNotificationOpenAsLogged(getMessageId(extras))) {
        return;
      }

      analyticsData = extras.getBundle(Constants.MessageNotificationKeys.ANALYTICS_DATA);
    } catch (RuntimeException e) {
      // The intent can come from anywhere and may be malformed, so never crash the host app while
      // reading analytics data out of it.
      Log.w(TAG, "Failed to get analytics data from notification intent extras.", e);
      return;
    }

    if (MessagingAnalytics.shouldUploadScionMetrics(analyticsData)) {
      MessagingAnalytics.logNotificationOpen(analyticsData);
    }
  }

  /**
   * Records {@code messageId} as having had its {@code notification_open} event logged, and returns
   * whether the caller should log it.
   *
   * <p>Returns {@code false} when this message id was logged recently, so that a message tapped
   * more than once (or delivered through both the create and the new-intent path) is only counted
   * once. A {@code null} id cannot be de-duplicated and is always logged, matching the SDK.
   */
  @VisibleForTesting
  boolean markNotificationOpenAsLogged(@Nullable String messageId) {
    if (messageId == null) {
      return true;
    }
    if (recentlyLoggedMessageIds.contains(messageId)) {
      return false;
    }
    if (recentlyLoggedMessageIds.size() >= RECENTLY_LOGGED_MESSAGE_IDS_MAX_SIZE) {
      recentlyLoggedMessageIds.poll();
    }
    recentlyLoggedMessageIds.add(messageId);
    return true;
  }

  /** Remote Message ID can be either one of the following... */
  @Nullable
  private static String getMessageId(@NonNull Bundle extras) {
    String messageId = extras.getString("google.message_id");
    if (messageId == null) messageId = extras.getString("message_id");
    return messageId;
  }

  /**
   * Handles a notification-tap intent.
   *
   * <p>{@code shouldNotifyStream} is {@code false} when the tap created this Activity (terminated
   * launch). In that case the message is stored for {@code getInitialMessage()} only, matching iOS
   * and the Dart API docs. It is {@code true} when the Activity already existed ({@link
   * #onNewIntent}), which is a resume from background and should fire {@code onMessageOpenedApp}.
   *
   * @see <a href="https://github.com/firebase/flutterfire/issues/18661">#18661</a>
   */
  private boolean handleNotificationIntent(@NonNull Intent intent, boolean shouldNotifyStream) {
    if (intent.getExtras() == null) {
      return false;
    }

    String messageId = getMessageId(intent.getExtras());
    if (messageId == null) {
      return false;
    }

    RemoteMessage remoteMessage = FlutterFirebaseMessagingReceiver.notifications.get(messageId);
    Map<String, Object> message;

    if (remoteMessage != null) {
      message = FlutterFirebaseMessagingUtils.remoteMessageToMap(remoteMessage);
    } else {
      // If we can't find a copy of the remote message in memory then check from our persisted
      // store. Note we don't remove it here as the user may still call getInitialMessage.
      message = FlutterFirebaseMessagingStore.getInstance().getFirebaseMessageMap(messageId);
    }

    if (message == null) {
      return false;
    }

    // Store this message for later use by getInitialMessage.
    initialMessage = message;

    FlutterFirebaseMessagingReceiver.notifications.remove(messageId);

    // On a terminated launch, getInitialMessage() owns this message.
    if (shouldNotifyStream) {
      invokeDartMethod("Messaging#onMessageOpenedApp", message);
    }
    mainActivity.setIntent(intent);
    return true;
  }

  @Override
  public Task<Map<String, Object>> getPluginConstantsForFirebaseApp(FirebaseApp firebaseApp) {
    TaskCompletionSource<Map<String, Object>> taskCompletionSource = new TaskCompletionSource<>();

    cachedThreadPool.execute(
        () -> {
          try {
            Map<String, Object> constants = new HashMap<>();
            if (firebaseApp.getName().equals("[DEFAULT]")) {
              FirebaseMessaging firebaseMessaging = FirebaseMessaging.getInstance();
              constants.put("AUTO_INIT_ENABLED", firebaseMessaging.isAutoInitEnabled());
            }
            taskCompletionSource.setResult(constants);

          } catch (Exception e) {
            taskCompletionSource.setException(e);
          }
        });

    return taskCompletionSource.getTask();
  }

  @Override
  public Task<Void> didReinitializeFirebaseCore() {
    TaskCompletionSource<Void> taskCompletionSource = new TaskCompletionSource<>();

    cachedThreadPool.execute(() -> taskCompletionSource.setResult(null));

    return taskCompletionSource.getTask();
  }
}
