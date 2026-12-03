// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:ui' show PluginUtilities;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
// ignore: implementation_imports
import 'package:firebase_messaging_platform_interface/src/method_channel/method_channel_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Test helpers implemented in `ios/Runner/RemoteNotificationTestChannel.swift`
/// and `android/app/src/main/kotlin/.../MainActivity.kt`.
const _remoteNotificationsChannel = MethodChannel('tests/remote_notifications');

/// Delivers a data message through the app delegate the same way iOS does when
/// a push arrives. Returns how many times the fetch completion handler was
/// called (`completionCount`) and with which `UIBackgroundFetchResult`
/// (`fetchResult`).
Future<Map<String, Object?>> deliverRemoteNotification(
  String messageId, {
  required bool inBackground,
}) async {
  final delivery = await _remoteNotificationsChannel
      .invokeMapMethod<String, Object?>('deliver', {
        'inBackground': inBackground,
        'userInfo': {
          'aps': {'content-available': 1},
          'gcm.message_id': messageId,
          'google.c.a.e': '1',
          'from': 'e2e',
          'test': 'remote-notification-delivery',
        },
      });
  return delivery!;
}

Future<bool> androidBackgroundHandlerEnabled() async {
  final enabled = await _remoteNotificationsChannel.invokeMethod<bool>(
    'backgroundHandlerEnabled',
  );
  return enabled ?? true;
}

/// Delivers one data message after the app has left the foreground, the way a
/// push does when nobody is using the app. Returns whether that happened in
/// the background, whether the receiver ran, and whether the background
/// service or its job started.
///
/// Pass [pluginHandle] and [userHandle] to store a handler first. Omit both
/// and any stored handler is cleared before the push.
Future<Map<String, Object?>> probeBackgroundDelivery(
  String messageId, {
  int? pluginHandle,
  int? userHandle,
}) async {
  final probe = await _remoteNotificationsChannel
      .invokeMapMethod<String, Object?>('probeBackgroundDelivery', {
        'messageId': messageId,
        if (pluginHandle != null) 'pluginHandle': pluginHandle,
        if (userHandle != null) 'userHandle': userHandle,
      })
      .timeout(const Duration(seconds: 20));
  return probe!;
}

/// Hands data messages to the plugin's broadcast receiver back to back, like
/// Google Play services does when several pushes arrive at once. Fails if the
/// app did not count as in the foreground, where messages go to `onMessage`.
///
/// [messageType] gives the broadcasts a `message_type`, as FCM does for
/// broadcasts that are not messages, such as `deleted_messages`.
Future<void> deliverToAndroidReceiver(
  List<String> messageIds, {
  String? messageType,
}) async {
  final delivery = await _remoteNotificationsChannel
      .invokeMapMethod<String, Object?>('deliverToReceiver', {
        'messageIds': messageIds,
        if (messageType != null) 'messageType': messageType,
      });
  expect(
    delivery!['foreground'],
    isTrue,
    reason: 'The app must be in the foreground with the screen unlocked.',
  );
}

/// Sends the broadcast Android sends when the user dismisses a notification
/// that firebase-messaging displayed, as built by the SDK. Returns once every
/// receiver of the broadcast has handled it. Fails if the app did not count as
/// in the foreground, where a dismissal read as a message reaches `onMessage`,
/// or if Firebase's own receiver did not handle the broadcast.
Future<void> dismissFirebaseNotification() async {
  final dismissal = await _remoteNotificationsChannel
      .invokeMapMethod<String, Object?>('dismissFirebaseNotification')
      .timeout(const Duration(seconds: 20));
  expect(
    dismissal!['foreground'],
    isTrue,
    reason: 'The app must be in the foreground with the screen unlocked.',
  );
  expect(
    dismissal['resultCode'],
    _activityResultOk,
    reason: "Firebase's own receiver did not handle the broadcast.",
  );
}

/// `Activity.RESULT_OK`.
const _activityResultOk = -1;

/// Entry point of the second engine started by the Android tests: listens to
/// `onMessage` and reports what it receives to `MainActivity.kt`.
@pragma('vm:entry-point')
Future<void> secondEngineMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('tests/second_engine');
  await channel.invokeMethod<void>('ready');
  FirebaseMessaging.onMessage.listen(
    (message) => channel.invokeMethod<void>('onMessage', message.messageId),
  );
  await channel.invokeMethod<void>('listening');
}

Future<void> _waitUntil(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!condition() && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

const _uiBackgroundFetchResultNewData = 0;

final List<RemoteMessage> _backgroundMessages = <RemoteMessage>[];

@pragma('vm:entry-point')
Future<void> _backgroundMessageHandler(RemoteMessage message) async {
  _backgroundMessages.add(message);
}

String _uniqueMessageId(String prefix) =>
    '$prefix-${DateTime.now().microsecondsSinceEpoch}';

/// Pushes delivered the way iOS and Android deliver them, run by
/// `e2e_test.dart` and on their own by `remote_notification_delivery_test.dart`.
void remoteNotificationDeliveryTests() {
  group(
    'remote notification delivery',
    () {
      test('a data message in the foreground reaches onMessage once', () async {
        final messageId = _uniqueMessageId('foreground');
        final received = <RemoteMessage>[];
        final subscription = FirebaseMessaging.onMessage
            .where((message) => message.messageId == messageId)
            .listen(received.add);
        addTearDown(subscription.cancel);

        final delivery = await deliverRemoteNotification(
          messageId,
          inBackground: false,
        );
        await Future<void>.delayed(const Duration(milliseconds: 500));

        expect(received, hasLength(1));
        expect(
          received.single.data,
          containsPair('test', 'remote-notification-delivery'),
        );
        expect(delivery['completionCount'], 1);
      });

      test('a data message in the background runs onBackgroundMessage once '
          'before the push completes', () async {
        FirebaseMessaging.onBackgroundMessage(_backgroundMessageHandler);
        final messageId = _uniqueMessageId('background');

        final delivery = await deliverRemoteNotification(
          messageId,
          inBackground: true,
        );

        expect(
          _backgroundMessages.where((m) => m.messageId == messageId),
          hasLength(1),
        );
        expect(delivery['completionCount'], 1);
        expect(delivery['fetchResult'], _uiBackgroundFetchResultNewData);
      });

      test('a background message that arrives before onBackgroundMessage is '
          'set runs it once it is', () async {
        // As when iOS launches the app in the background for a push: the
        // message reaches Dart before `main()` has registered the handler.
        // Registering it once first tells the native side the app has one.
        FirebaseMessaging.onBackgroundMessage(_backgroundMessageHandler);
        await Future<void>.delayed(const Duration(milliseconds: 100));
        FirebaseMessagingPlatform.onBackgroundMessage = null;
        // Messages wait for a handler while the app starts using messaging;
        // restart that window, the app has been running for a while.
        MethodChannelFirebaseMessaging.setMethodCallHandlers();
        final messageId = _uniqueMessageId('before-handler');

        final delivery = deliverRemoteNotification(
          messageId,
          inBackground: true,
        );
        await Future<void>.delayed(const Duration(milliseconds: 500));
        expect(
          _backgroundMessages.where((m) => m.messageId == messageId),
          isEmpty,
        );

        FirebaseMessaging.onBackgroundMessage(_backgroundMessageHandler);
        final result = await delivery;

        expect(
          _backgroundMessages.where((m) => m.messageId == messageId),
          hasLength(1),
        );
        expect(result['completionCount'], 1);
        expect(result['fetchResult'], _uiBackgroundFetchResultNewData);
      });

      test('messages sent before Dart handles the channel are all kept '
          'until it does', () async {
        // As when pushes arrive before the app starts using messaging: Flutter
        // keeps a single message by default.
        final messageIds = [
          for (var i = 0; i < 3; i++) _uniqueMessageId('buffered-$i'),
        ];
        final received = <String?>[];
        final subscription = FirebaseMessaging.onMessage
            .where((message) => messageIds.contains(message.messageId))
            .listen((message) => received.add(message.messageId));
        addTearDown(subscription.cancel);

        MethodChannelFirebaseMessaging.channel.setMethodCallHandler(null);
        addTearDown(MethodChannelFirebaseMessaging.setMethodCallHandlers);
        for (final messageId in messageIds) {
          await deliverRemoteNotification(messageId, inBackground: false);
        }
        expect(received, isEmpty);

        MethodChannelFirebaseMessaging.setMethodCallHandlers();
        await Future<void>.delayed(const Duration(milliseconds: 500));

        expect(received, messageIds);
      });

      test('a later push that reuses a message ID is handled again', () async {
        // Some servers send pushes straight to APNs with a fixed
        // `gcm.message_id`: only the duplicate within one delivery from iOS
        // may be dropped.
        final messageId = _uniqueMessageId('reused-id');
        final received = <RemoteMessage>[];
        final subscription = FirebaseMessaging.onMessage
            .where((message) => message.messageId == messageId)
            .listen(received.add);
        addTearDown(subscription.cancel);

        final first = await deliverRemoteNotification(
          messageId,
          inBackground: false,
        );
        final second = await deliverRemoteNotification(
          messageId,
          inBackground: false,
        );
        await Future<void>.delayed(const Duration(milliseconds: 500));

        expect(received, hasLength(2));
        expect(first['completionCount'], 1);
        expect(second['completionCount'], 1);
      });
    },
    // Pushes are delivered through the iOS app delegate.
    skip: kIsWeb || defaultTargetPlatform != TargetPlatform.iOS,
  );

  group(
    'remote notification delivery on Android',
    () {
      test('every message received in the foreground reaches onMessage once '
          'and in order', () async {
        final messageIds = [
          for (var i = 0; i < 5; i++) _uniqueMessageId('foreground-$i'),
        ];
        final received = <RemoteMessage>[];
        final subscription = FirebaseMessaging.onMessage
            .where((message) => messageIds.contains(message.messageId))
            .listen(received.add);
        addTearDown(subscription.cancel);

        await deliverToAndroidReceiver(messageIds);
        await _waitUntil(() => received.length >= messageIds.length);
        // Leave time for an unexpected duplicate to show up.
        await Future<void>.delayed(const Duration(milliseconds: 500));

        expect(received.map((message) => message.messageId), messageIds);
        expect(
          received.first.data,
          containsPair('test', 'remote-notification-delivery'),
        );
      });

      test('a deleted messages broadcast does not reach onMessage', () async {
        final deletedMessagesId = _uniqueMessageId('deleted-messages');
        final messageId = _uniqueMessageId('after-deleted-messages');
        final received = <String?>[];
        final subscription = FirebaseMessaging.onMessage
            .where(
              (m) =>
                  m.messageId == deletedMessagesId || m.messageId == messageId,
            )
            .listen((message) => received.add(message.messageId));
        addTearDown(subscription.cancel);

        // Like the broadcast FCM sends when it has deleted messages pending for
        // the app.
        await deliverToAndroidReceiver([
          deletedMessagesId,
        ], messageType: 'deleted_messages');
        // Anything the broadcast sends to onMessage arrives before this message.
        await deliverToAndroidReceiver([messageId]);
        await _waitUntil(() => received.contains(messageId));

        expect(received, <String?>[messageId]);
      });

      test('dismissing a notification displayed by Firebase does not reach '
          'onMessage', () async {
        final messageId = _uniqueMessageId('after-dismissal');
        final received = <String?>[];
        // Read as a message, the dismissal has no ID.
        final subscription = FirebaseMessaging.onMessage
            .where((m) => m.messageId == null || m.messageId == messageId)
            .listen((message) => received.add(message.messageId));
        addTearDown(subscription.cancel);

        await dismissFirebaseNotification();
        // Anything the dismissal sends to onMessage arrives before this message.
        await deliverToAndroidReceiver([messageId]);
        await _waitUntil(() => received.contains(messageId));

        expect(received, <String?>[messageId]);
      });

      test('an engine that starts listening later only gets the messages '
          'received after', () async {
        final before = _uniqueMessageId('before-second-engine');
        final after = _uniqueMessageId('after-second-engine');
        final received = <String?>[];
        final subscription = FirebaseMessaging.onMessage
            .where((m) => m.messageId == before || m.messageId == after)
            .listen((message) => received.add(message.messageId));
        addTearDown(subscription.cancel);

        await deliverToAndroidReceiver([before]);
        await _waitUntil(() => received.isNotEmpty);
        addTearDown(
          () => _remoteNotificationsChannel.invokeMethod<void>(
            'stopSecondEngine',
          ),
        );
        await _remoteNotificationsChannel
            .invokeMethod<void>('startSecondEngine', {
              'callbackHandle': PluginUtilities.getCallbackHandle(
                secondEngineMain,
              )!.toRawHandle(),
            })
            .timeout(const Duration(seconds: 20));
        await deliverToAndroidReceiver([after]);
        await _waitUntil(() => received.length >= 2);
        // Leave time for an unexpected delivery to the second engine.
        await Future<void>.delayed(const Duration(seconds: 1));
        final secondEngine = await _remoteNotificationsChannel
            .invokeListMethod<String>('secondEngineMessages');

        expect(received, <String>[before, after]);
        expect(secondEngine, <String>[after]);
      });

      test('messages sent before an engine listens are kept until it does', () async {
        final messageIds = [
          for (var i = 0; i < 3; i++) _uniqueMessageId('buffered-$i'),
        ];
        final received = <String?>[];
        final subscription = FirebaseMessaging.onMessage
            .where((message) => messageIds.contains(message.messageId))
            .listen((message) => received.add(message.messageId));
        addTearDown(subscription.cancel);
        // The example app is already listening, so this is the unsubscribe.
        await MethodChannelFirebaseMessaging.setAndroidForegroundMessageListening(
          false,
        );
        addTearDown(
          () =>
              MethodChannelFirebaseMessaging.setAndroidForegroundMessageListening(
                true,
              ),
        );

        await deliverToAndroidReceiver(messageIds);
        await Future<void>.delayed(const Duration(milliseconds: 500));
        expect(received, isEmpty);

        await MethodChannelFirebaseMessaging.setAndroidForegroundMessageListening(
          true,
        );
        await _waitUntil(() => received.length >= messageIds.length);

        expect(received, messageIds);
      });
    },
    // Pushes are delivered through the plugin's broadcast receiver.
    skip: kIsWeb || defaultTargetPlatform != TargetPlatform.android,
  );
}
