// ignore_for_file: require_trailing_commas
// Copyright 2020, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import '../method_channel/method_channel_messaging.dart';

/// Defines an interface to work with Messaging on web and mobile.
abstract class FirebaseMessagingPlatform extends PlatformInterface {
  /// Create an instance using [app].
  FirebaseMessagingPlatform({this.appInstance}) : super(token: _token);

  /// Create an instance with a [FirebaseApp] using an existing instance.
  factory FirebaseMessagingPlatform.instanceFor({
    required FirebaseApp app,
    required Map<dynamic, dynamic> pluginConstants,
  }) {
    return FirebaseMessagingPlatform.instance
        .delegateFor(app: app)
        .setInitialValues(
          isAutoInitEnabled: pluginConstants['AUTO_INIT_ENABLED'],
        );
  }

  /// The [FirebaseApp] this instance was initialized with.
  @protected
  final FirebaseApp? appInstance;

  /// Returns the [FirebaseApp] for the current instance.
  FirebaseApp get app {
    if (appInstance == null) {
      return Firebase.app();
    }

    return appInstance!;
  }

  static final Object _token = Object();

  static FirebaseMessagingPlatform? _instance;

  /// The current default [FirebaseMessagingPlatform] instance.
  ///
  /// It will always default to [MethodChannelFirebaseMessaging]
  /// if no other implementation was provided.
  static FirebaseMessagingPlatform get instance {
    if (_instance == null) {
      // This is only called for method channels since Web is setting the instance before we use `get`
      MethodChannelFirebaseMessaging.setMethodCallHandlers();
    }
    return _instance ??= MethodChannelFirebaseMessaging.instance;
  }

  // Native events only reach these streams once the default instance has set
  // up its method channel handler, so listening sets it up instead of relying
  // on the app having called another messaging API first.
  static void _ensureInstance() {
    try {
      instance;
    } catch (_) {
      // No binding yet (e.g. a unit test without one), so no native events
      // can arrive either. The handler is set up when `instance` is used.
    }
  }

  /// Returns the cached FCM registration token for [app] without initializing
  /// the default platform instance or installing its method channel handler.
  ///
  /// Uses [FirebaseMessagingPlatform.instance] when one has already been set.
  /// Otherwise calls the method-channel implementation for [app] directly.
  static Future<String?> getCachedTokenForApp(FirebaseApp app) {
    final existing = _instance;
    if (existing != null) {
      return existing.delegateFor(app: app).setInitialValues().getCachedToken();
    }
    return MethodChannelFirebaseMessaging(app: app).getCachedToken();
  }

  /// Sets the [FirebaseMessagingPlatform.instance]
  static set instance(FirebaseMessagingPlatform instance) {
    PlatformInterface.verify(instance, _token);
    _instance = instance;
  }

  /// Returns a Stream that is called when an incoming FCM payload is received whilst
  /// the Flutter instance is in the foreground.
  ///
  /// To handle messages whilst the app is in the background or terminated,
  /// see [onBackgroundMessage].
  // ignore: close_sinks, never closed
  static final StreamController<RemoteMessage> onMessage =
      StreamController<RemoteMessage>.broadcast(onListen: _ensureInstance);

  /// Returns a [Stream] that is called when a user presses a notification displayed
  /// via FCM.
  ///
  /// A Stream event will be sent if the app has opened from a background state
  /// (not terminated).
  ///
  /// If your app is opened via a notification whilst the app is terminated,
  /// see [getInitialMessage].
  // ignore: close_sinks, never closed
  static final StreamController<RemoteMessage> onMessageOpenedApp =
      StreamController<RemoteMessage>.broadcast(onListen: _ensureInstance);

  static BackgroundMessageHandler? _onBackgroundMessageHandler;

  /// Set a message handler function which is called when the app is in the
  /// background or terminated.
  ///
  /// This provided handler must be a top-level function and cannot be
  /// anonymous otherwise an [ArgumentError] will be thrown.
  static BackgroundMessageHandler? get onBackgroundMessage {
    return _onBackgroundMessageHandler;
  }

  /// Allows the background message handler to be created and calls the
  /// instance delegate [registerBackgroundMessageHandler] to perform any
  /// platform specific registration logic.
  static set onBackgroundMessage(BackgroundMessageHandler? handler) {
    _onBackgroundMessageHandler = handler;

    if (handler != null) {
      MethodChannelFirebaseMessaging.backgroundMessageHandlerSet();
      instance.registerBackgroundMessageHandler(handler);
    }
  }

  /// Enables delegates to create new instances of themselves if a none default
  /// [FirebaseApp] instance is required by the user.
  @protected
  FirebaseMessagingPlatform delegateFor({required FirebaseApp app}) {
    throw UnimplementedError('delegateFor() is not implemented');
  }

  /// Sets any initial values on the instance.
  ///
  /// Platforms with Method Channels can provide constant values to be available
  /// before the instance has initialized to prevent any unnecessary async
  /// calls.
  @protected
  FirebaseMessagingPlatform setInitialValues({bool? isAutoInitEnabled}) {
    throw UnimplementedError('setInitialValues() is not implemented');
  }

  /// Returns whether messaging auto initialization is enabled or disabled for the device.
  bool get isAutoInitEnabled {
    throw UnimplementedError('isAutoInitEnabled is not implemented');
  }

  /// If the application has been opened from a terminated state via a [RemoteMessage]
  /// (containing a [Notification]), it will be returned, otherwise it will be `null`.
  ///
  /// Once the [Notification] has been consumed, it will be removed and further
  /// calls to [getInitialMessage] will be `null`.
  ///
  /// This should be used to determine whether specific notification interaction
  /// should open the app with a specific purpose (e.g. opening a chat message,
  /// specific screen etc).
  ///
  /// on Android, if the message was received in the foreground, and the notification was
  /// pressed whilst the app is in a background/terminated state, this will return `null`.
  Future<RemoteMessage?> getInitialMessage() {
    throw UnimplementedError('getInitialMessage() is not implemented');
  }

  /// Allows delegates to create a background message handler implementation.
  ///
  /// For example, on native platforms this could be to setup an isolate, whereas
  /// on web a service worker can be registered.
  void registerBackgroundMessageHandler(BackgroundMessageHandler handler) {
    throw UnimplementedError(
      'registerBackgroundMessageHandler() is not implemented',
    );
  }

  /// Removes access to an FCM token previously authorized with optional [senderId].
  ///
  /// Messages sent by the server to this token will fail.
  @Deprecated('Use unregister() and onUnregistered instead.')
  Future<void> deleteToken() {
    throw UnimplementedError('deleteToken() is not implemented');
  }

  /// On iOS & MacOS, it is possible to get the users APNs token. This may be required
  /// if you want to send messages to your iOS devices without using the FCM service.
  Future<String?> getAPNSToken() {
    throw UnimplementedError('getAPNSToken() is not implemented');
  }

  /// Returns the FCM registration token without asking for notification
  /// permission, or `null` when there is none to return.
  ///
  /// Returns `null` in each of these cases:
  ///
  /// * No token is stored.
  /// * The app sets `firebase_messaging_installation_id_enabled` on Android
  ///   or `FirebaseMessagingInstallationIdEnabled` on Apple platforms.
  /// * On web, notification permission has not been granted.
  ///
  /// On Android and Apple platforms, when no token is stored the call returns
  /// `null` without waiting and starts fetching one for later calls. On web,
  /// it fetches a token and waits for it.
  Future<String?> getCachedToken() {
    throw UnimplementedError('getCachedToken() is not implemented');
  }

  /// Registers the current app instance with Firebase Cloud Messaging.
  ///
  /// Once registration completes, [onRegistered] provides the Firebase
  /// Installation ID (FID) that can be used as the direct-send target for this
  /// app instance.
  Future<void> register({String? vapidKey, String? serviceWorkerScriptPath}) {
    throw UnimplementedError('register() is not implemented');
  }

  /// Unregisters the current app instance with Firebase Cloud Messaging.
  ///
  /// Once unregistration completes, [onUnregistered] provides the Firebase
  /// Installation ID (FID) that is no longer active for direct-send messaging.
  Future<void> unregister() {
    throw UnimplementedError('unregister() is not implemented');
  }

  /// Fires when this app instance is registered with Firebase Cloud Messaging.
  ///
  /// The event value is the Firebase Installation ID (FID) that should be sent
  /// to your backend for direct-send messaging.
  Stream<String> get onRegistered {
    throw UnimplementedError('onRegistered is not implemented');
  }

  /// Fires when this app instance is unregistered from Firebase Cloud Messaging.
  ///
  /// The event value is the Firebase Installation ID (FID) that should be
  /// removed from your backend.
  Stream<String> get onUnregistered {
    throw UnimplementedError('onUnregistered is not implemented');
  }

  /// Returns the default FCM token for this device and optionally [senderId].
  @Deprecated('Use register() and onRegistered instead.')
  Future<String?> getToken({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) {
    throw UnimplementedError('getToken() is not implemented');
  }

  /// Fires when a new FCM token is generated.
  @Deprecated('Use onRegistered instead.')
  Stream<String> get onTokenRefresh {
    throw UnimplementedError('onTokenRefresh is not implemented');
  }

  /// Returns the current [NotificationSettings].
  ///
  /// To request permissions, call [requestPermission].
  Future<NotificationSettings> getNotificationSettings() {
    throw UnimplementedError('getNotificationSettings() is not implemented');
  }

  /// isSupported() informs web users whether
  /// the browser supports Firebase.Messaging
  Future<bool> isSupported() {
    throw UnimplementedError('isSupported() is not implemented');
  }

  /// Prompts the user for notification permissions.
  ///
  /// On iOS, a dialog is shown requesting the users permission.
  /// If [provisional] is set to `true`, silent notification permissions will be
  /// automatically granted. When notifications are delivered to the device, the
  /// user will be presented with an option to disable notifications, keep receiving
  /// them silently or enable prominent notifications.
  ///
  /// On Android, is it not required to call this method. If called however,
  /// a [NotificationSettings] class will be returned with
  /// [NotificationSettings.authorizationStatus] returning
  /// [AuthorizationStatus.authorized].
  ///
  /// On Web, a popup requesting the users permission is shown using the native
  /// browser API.
  Future<NotificationSettings> requestPermission({
    /// Request permission to display alerts. Defaults to `true`.
    ///
    /// iOS only.
    bool alert = true,

    /// Request permission for Siri to automatically read out notification messages over AirPods.
    /// Defaults to `false`.
    ///
    /// iOS only.
    bool announcement = false,

    /// Request permission to update the application badge. Defaults to `true`.
    ///
    /// iOS only.
    bool badge = true,

    /// Request permission to display notifications in a CarPlay environment.
    /// Defaults to `false`.
    ///
    /// iOS only.
    bool carPlay = false,

    /// Request permission for critical alerts. Defaults to `false`.
    ///
    /// Note; your application must explicitly state reasoning for enabling
    /// critical alerts during the App Store review process or your may be
    /// rejected.
    ///
    /// iOS only.
    bool criticalAlert = false,

    /// Request permission to provisionally create non-interrupting notifications.
    /// Defaults to `false`.
    ///
    /// iOS only.
    bool provisional = false,

    /// Request permission to play sounds. Defaults to `true`.
    ///
    /// iOS only.
    bool sound = true,

    /// Request permission for an option indicating the system should display a button for in-app notification settings.
    /// Defaults to `false`.
    ///
    /// iOS/macOS only.
    bool providesAppNotificationSettings = false,
  }) {
    throw UnimplementedError('requestPermission() is not implemented');
  }

  /// Enable or disable auto-initialization of Firebase Cloud Messaging.
  Future<void> setAutoInitEnabled(bool enabled) async {
    throw UnimplementedError('setAutoInitEnabled() is not implemented');
  }

  /// Sets the presentation options for iOS based notifications when received in
  /// the foreground.
  ///
  /// By default, on iOS devices notification messages are only shown when
  /// the application is in the background or terminated. Calling this method
  /// updates these settings to allow a notification to trigger feedback to the
  /// user.
  ///
  /// Important: The requested permissions and those set by the user take priority
  /// over these settings.
  ///
  /// - [alert] Causes a notification message to display in the foreground, overlaying
  ///   the current application (heads up mode).
  /// - [badge] The application badge count will be updated if the application is
  ///   in the foreground.
  /// - [sound] The device will trigger a sound if the application is in the foreground.
  ///
  /// If all arguments are `false`, a notification message will not be displayed in the
  /// foreground.
  Future<void> setForegroundNotificationPresentationOptions({
    required bool alert,
    required bool badge,
    required bool sound,
  }) {
    throw UnimplementedError(
      'setForegroundNotificationPresentationOptions() is not implemented',
    );
  }

  /// Subscribe to topic in background.
  ///
  /// [topic] must match the following regular expression:
  /// `[a-zA-Z0-9-_.~%]{1,900}`.
  Future<void> subscribeToTopic(String topic) {
    throw UnimplementedError('subscribeToTopic() is not implemented');
  }

  /// Unsubscribe from topic in background.
  Future<void> unsubscribeFromTopic(String topic) {
    throw UnimplementedError('unsubscribeFromTopic() is not implemented');
  }

  /// Enables or disables Firebase Cloud Messaging message delivery metrics export to BigQuery.
  ///
  /// On iOS, you need to follow [this guide](https://firebase.google.com/docs/cloud-messaging/understand-delivery?platform=ios#enable_delivery_data_export_for_background_notifications)
  /// in order to export metrics to BigQuery.
  /// On Web, you need to setup a [service worker](https://firebase.google.com/docs/cloud-messaging/js/client) and call `experimentalSetDeliveryMetricsExportedToBigQueryEnabled(messaging, true)`
  Future<void> setDeliveryMetricsExportToBigQuery(bool enabled) {
    throw UnimplementedError(
      'setDeliveryMetricsExportToBigQuery() is not implemented',
    );
  }
}
