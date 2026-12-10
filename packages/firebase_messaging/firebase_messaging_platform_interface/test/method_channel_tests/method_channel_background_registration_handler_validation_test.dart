// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:firebase_messaging_platform_interface/src/method_channel/method_channel_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mock.dart';

void main() {
  setupFirebaseMessagingMocks();

  late FirebaseApp app;
  var attempts = 0;

  setUpAll(() async {
    app = await Firebase.initializeApp();
  });

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    attempts = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannelFirebaseMessaging.channel, (
          call,
        ) async {
          if (call.method == 'Messaging#startBackgroundIsolate') {
            attempts++;
          }
          return <String, dynamic>{};
        });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannelFirebaseMessaging.channel, null);
  });

  test(
    'throws ArgumentError for a non-top-level handler and still retries',
    () async {
      final messaging = MethodChannelFirebaseMessaging(app: app);
      final anonymousHandler = (RemoteMessage message) async {};

      await expectLater(
        messaging.registerBackgroundMessageHandler(anonymousHandler),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        attempts,
        0,
        reason: 'an invalid handler must not start the background isolate',
      );

      // The rejected handler must not be kept as the shared initialization,
      // otherwise a valid registration is never attempted.
      await messaging.registerBackgroundMessageHandler(_backgroundHandler);
      expect(attempts, 1, reason: 'a valid registration must still run');
    },
  );
}

Future<void> _backgroundHandler(RemoteMessage message) async {}
