// ignore_for_file: deprecated_member_use, require_trailing_commas
// Copyright 2020 The Chromium Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:firebase_messaging_platform_interface/src/method_channel/method_channel_messaging.dart';
import 'package:firebase_messaging_platform_interface/src/pigeon/messages.pigeon.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import '../mock.dart';
import '../pigeon/test_api.dart';

void main() {
  setupFirebaseMessagingMocks();

  late FirebaseApp app;
  late FirebaseMessagingPlatform messaging;
  final List<MethodCall> log = <MethodCall>[];

  group('$MethodChannelFirebaseMessaging', () {
    setUpAll(() async {
      app = await Firebase.initializeApp();

      handleMethodCall((call) async {
        log.add(call);
        switch (call.method) {
          case 'Messaging#deleteToken':
          case 'Messaging#register':
          case 'Messaging#unregister':
          case 'Messaging#subscribeToTopic':
          case 'Messaging#unsubscribeFromTopic':
            return null;
          case 'Messaging#getAPNSToken':
          case 'Messaging#getToken':
            return {'token': 'test_token'};
          case 'Messaging#hasPermission':
          case 'Messaging#requestPermission':
          case 'Messaging#getNotificationSettings':
            return {
              'authorizationStatus': 1,
              'alert': 1,
              'announcement': 0,
              'badge': 1,
              'carPlay': 0,
              'criticalAlert': 0,
              'provisional': 0,
              'sound': 1,
              'providesAppNotificationSettings': 0,
            };
          case 'Messaging#setAutoInitEnabled':
            return {'isAutoInitEnabled': call.arguments['enabled']};
          case 'Messaging#deleteInstanceID':
            return true;
          default:
            return <String, dynamic>{};
        }
      });
    });

    setUp(() {
      // Default platform to run tests against; can be overridden for each test.
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      log.clear();
      _HostApi.settings = _authorizedSettings;
      TestFirebaseMessagingHostApi.setUp(_HostApi(log));
      messaging = MethodChannelFirebaseMessaging(app: app);
    });

    tearDown(() {
      TestFirebaseMessagingHostApi.setUp(null);
    });

    group('$FirebaseMessagingPlatform()', () {
      test('$MethodChannelFirebaseMessaging is the default instance', () {
        expect(
          FirebaseMessagingPlatform.instance,
          isA<MethodChannelFirebaseMessaging>(),
        );
      });

      test('Cannot be implemented with `implements`', () {
        expect(() {
          FirebaseMessagingPlatform.instance =
              ImplementsFirebaseMessagingPlatform();
        }, throwsAssertionError);
      });

      test('Can be extended', () {
        FirebaseMessagingPlatform.instance = ExtendsFirebaseMessagingPlatform();
      });

      test('Can be mocked with `implements`', () {
        final FirebaseMessagingPlatform mock = MocksFirebaseMessagingPlatform();
        FirebaseMessagingPlatform.instance = mock;
      });
    });

    test('delegateFor()', () {
      final testMessaging = TestMethodChannelFirebaseMessaging(Firebase.app());
      final result = testMessaging.delegateFor(app: Firebase.app());

      expect(result, isA<FirebaseMessagingPlatform>());
      expect(result.app, isA<FirebaseApp>());
    });

    group('setInitialValues()', () {
      test('when isAutoInitEnabled is false', () {
        final testMessaging = TestMethodChannelFirebaseMessaging(
          Firebase.app(),
        );
        final result = testMessaging.setInitialValues(isAutoInitEnabled: false);
        expect(result, isA<FirebaseMessagingPlatform>());
        expect(result.isAutoInitEnabled, isFalse);
      });

      test('when isAutoInitEnabled is true', () {
        final testMessaging = TestMethodChannelFirebaseMessaging(
          Firebase.app(),
        );
        final result = testMessaging.setInitialValues(isAutoInitEnabled: true);
        expect(result, isA<FirebaseMessagingPlatform>());
        expect(result.isAutoInitEnabled, isTrue);
      });
    });

    test('isAutoInitEnabled', () {
      // ignore: invalid_use_of_protected_member
      messaging.setInitialValues(isAutoInitEnabled: true);
      expect(messaging.isAutoInitEnabled, isTrue);
    });

    test('deleteToken', () async {
      await messaging.deleteToken();

      // check native method was called
      expect(log, <Matcher>[
        isMethodCall(
          'deleteToken',
          arguments: <String, dynamic>{'appName': defaultFirebaseAppName},
        ),
      ]);
    });

    test('getAPNSToken', () async {
      // not applicable to android
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await messaging.getAPNSToken();

      // check native method was called
      expect(log, <Matcher>[
        isMethodCall(
          'Messaging#getAPNSToken',
          arguments: <String, dynamic>{'appName': defaultFirebaseAppName},
        ),
      ]);
    });

    test('getToken', () async {
      await messaging.getToken();

      // check native method was called
      expect(log, <Matcher>[
        isMethodCall(
          'getToken',
          arguments: <String, dynamic>{'appName': defaultFirebaseAppName},
        ),
      ]);
    });

    test('getNotificationSettings', () async {
      final settings = await messaging.getNotificationSettings();
      expect(settings, isA<NotificationSettings>());
      expect(
        settings.authorizationStatus,
        equals(AuthorizationStatus.authorized),
      );

      // check native method was called
      expect(log, <Matcher>[
        isMethodCall(
          'getNotificationSettings',
          arguments: <String, dynamic>{'appName': defaultFirebaseAppName},
        ),
      ]);
    });

    test(
      'getNotificationSettings returns notDetermined when authorizationStatus is -1',
      () async {
        _HostApi.settings = FcmNotificationSettings(
          authorizationStatus: -1,
          alert: -1,
          announcement: -1,
          badge: -1,
          carPlay: -1,
          criticalAlert: -1,
          sound: -1,
          providesAppNotificationSettings: -1,
        );

        final settings = await messaging.getNotificationSettings();
        expect(
          settings.authorizationStatus,
          equals(AuthorizationStatus.notDetermined),
        );
      },
    );

    test(
      'getNotificationSettings returns deniedPermanently when authorizationStatus is 3',
      () async {
        _HostApi.settings = FcmNotificationSettings(
          authorizationStatus: 3,
          alert: 0,
          announcement: 0,
          badge: 0,
          carPlay: 0,
          criticalAlert: 0,
          sound: 0,
          providesAppNotificationSettings: 0,
        );

        final settings = await messaging.getNotificationSettings();
        expect(
          settings.authorizationStatus,
          equals(AuthorizationStatus.deniedPermanently),
        );
      },
    );

    test('register', () async {
      await messaging.register();

      // check native method was called
      expect(log, <Matcher>[
        isMethodCall(
          'register',
          arguments: <String, dynamic>{'appName': defaultFirebaseAppName},
        ),
      ]);
    });

    test('register with web options', () async {
      await messaging.register(
        vapidKey: 'test-vapid-key',
        serviceWorkerScriptPath: 'custom-messaging-sw.js',
      );

      // check native method was called
      expect(log, <Matcher>[
        isMethodCall(
          'register',
          arguments: <String, dynamic>{'appName': defaultFirebaseAppName},
        ),
      ]);
    });

    test('unregister', () async {
      await messaging.unregister();

      // check native method was called
      expect(log, <Matcher>[
        isMethodCall(
          'unregister',
          arguments: <String, dynamic>{'appName': defaultFirebaseAppName},
        ),
      ]);
    });

    test('requestPermission', () async {
      // test android response
      final androidPermissions = await messaging.requestPermission();
      expect(
        androidPermissions.authorizationStatus,
        equals(AuthorizationStatus.authorized),
      );
      // clear log
      log.clear();

      // test other platforms
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final iosStatus = await messaging.requestPermission();
      expect(iosStatus.authorizationStatus, isA<AuthorizationStatus>());
      expect(
        iosStatus.authorizationStatus,
        equals(AuthorizationStatus.authorized),
      );

      // check native method was called
      expect(log, <Matcher>[
        isMethodCall(
          'Messaging#requestPermission',
          arguments: <String, dynamic>{
            'appName': defaultFirebaseAppName,
            'permissions': <String, bool>{
              'alert': true,
              'announcement': false,
              'badge': true,
              'carPlay': false,
              'criticalAlert': false,
              'provisional': false,
              'sound': true,
              'providesAppNotificationSettings': false,
            },
          },
        ),
      ]);
    });

    test('setAutoInitEnabled sets to true', () async {
      await messaging.setAutoInitEnabled(true);
      expect(messaging.isAutoInitEnabled, isTrue);

      // check native method was called
      expect(log, <Matcher>[
        isMethodCall(
          'setAutoInitEnabled',
          arguments: <String, dynamic>{
            'appName': defaultFirebaseAppName,
            'enabled': true,
          },
        ),
      ]);
    });

    test('setAutoInitEnabled sets to false', () async {
      await messaging.setAutoInitEnabled(false);
      expect(messaging.isAutoInitEnabled, isFalse);

      // check native method was called
      expect(log, <Matcher>[
        isMethodCall(
          'setAutoInitEnabled',
          arguments: <String, dynamic>{
            'appName': defaultFirebaseAppName,
            'enabled': false,
          },
        ),
      ]);
    });

    test('onTokenRefresh', () {
      expect(messaging.onTokenRefresh, isA<Stream<String>>());
    });

    test('onRegistered', () {
      expect(messaging.onRegistered, isA<Stream<String>>());
    });

    test('onUnregistered', () {
      expect(messaging.onUnregistered, isA<Stream<String>>());
    });

    test('subscribeToTopic', () async {
      const topic = 'test-topic';
      await messaging.subscribeToTopic(topic);

      // check native method was called
      expect(log, <Matcher>[
        isMethodCall(
          'subscribeToTopic',
          arguments: <String, dynamic>{
            'appName': defaultFirebaseAppName,
            'topic': topic,
          },
        ),
      ]);
    });

    test('unsubscribeFromTopic', () async {
      const topic = 'test-topic';
      await messaging.unsubscribeFromTopic(topic);

      // check native method was called
      expect(log, <Matcher>[
        isMethodCall(
          'unsubscribeFromTopic',
          arguments: <String, dynamic>{
            'appName': defaultFirebaseAppName,
            'topic': topic,
          },
        ),
      ]);
    });
  });
}

class ImplementsFirebaseMessagingPlatform extends Mock
    implements FirebaseMessagingPlatform {}

class MocksFirebaseMessagingPlatform extends Mock
    with MockPlatformInterfaceMixin
    implements FirebaseMessagingPlatform {}

class ExtendsFirebaseMessagingPlatform extends FirebaseMessagingPlatform {}

class TestMethodChannelFirebaseMessaging
    extends MethodChannelFirebaseMessaging {
  TestMethodChannelFirebaseMessaging(FirebaseApp app) : super(app: app);
}

final FcmNotificationSettings _authorizedSettings = FcmNotificationSettings(
  authorizationStatus: 1,
  alert: 1,
  announcement: 0,
  badge: 1,
  carPlay: 0,
  criticalAlert: 0,
  sound: 1,
  providesAppNotificationSettings: 0,
);

class _HostApi implements TestFirebaseMessagingHostApi {
  _HostApi(this.log);

  final List<MethodCall> log;

  static FcmNotificationSettings settings = _authorizedSettings;

  void _record(String method, [Object? arguments]) {
    log.add(MethodCall(method, arguments));
  }

  @override
  Future<FcmRemoteMessage?> getInitialMessage(String appName) async {
    _record('getInitialMessage', <String, dynamic>{'appName': appName});
    return null;
  }

  @override
  Future<void> deleteToken(String appName) async {
    _record('deleteToken', <String, dynamic>{'appName': appName});
  }

  @override
  Future<String?> getToken(String appName) async {
    _record('getToken', <String, dynamic>{'appName': appName});
    return 'test_token';
  }

  @override
  Future<void> register(String appName) async {
    _record('register', <String, dynamic>{'appName': appName});
  }

  @override
  Future<void> unregister(String appName) async {
    _record('unregister', <String, dynamic>{'appName': appName});
  }

  @override
  Future<FcmNotificationSettings> getNotificationSettings(
    String appName,
  ) async {
    _record('getNotificationSettings', <String, dynamic>{'appName': appName});
    return settings;
  }

  @override
  Future<FcmNotificationSettings> requestPermission(String appName) async {
    _record('requestPermission', <String, dynamic>{'appName': appName});
    return settings;
  }

  @override
  Future<bool> setAutoInitEnabled(String appName, bool enabled) async {
    _record('setAutoInitEnabled', <String, dynamic>{
      'appName': appName,
      'enabled': enabled,
    });
    return enabled;
  }

  @override
  Future<void> subscribeToTopic(String appName, String topic) async {
    _record('subscribeToTopic', <String, dynamic>{
      'appName': appName,
      'topic': topic,
    });
  }

  @override
  Future<void> unsubscribeFromTopic(String appName, String topic) async {
    _record('unsubscribeFromTopic', <String, dynamic>{
      'appName': appName,
      'topic': topic,
    });
  }

  @override
  Future<void> setDeliveryMetricsExportToBigQuery(
    String appName,
    bool enabled,
  ) async {
    _record('setDeliveryMetricsExportToBigQuery', <String, dynamic>{
      'appName': appName,
      'enabled': enabled,
    });
  }

  @override
  Future<void> startBackgroundIsolate(
    int pluginCallbackHandle,
    int userCallbackHandle,
  ) async {
    _record('startBackgroundIsolate', <String, dynamic>{
      'pluginCallbackHandle': pluginCallbackHandle,
      'userCallbackHandle': userCallbackHandle,
    });
  }
}
