// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:firebase_messaging_platform_interface/src/method_channel/method_channel_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mock.dart';

void main() {
  setupFirebaseMessagingMocks();

  late FirebaseApp app;
  var attempts = 0;
  late Completer<void> firstPlatformCall;

  setUpAll(() async {
    app = await Firebase.initializeApp();
  });

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    attempts = 0;\n    firstPlatformCall = Completer<void>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(MethodChannelFirebaseMessaging.channel, (
          call,
        ) async {
          if (call.method == 'Messaging#startBackgroundIsolate') {
            attempts++;
            if (attempts == 1) {
              await firstPlatformCall.future;
              throw PlatformException(code: 'temporary');
            }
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
    'shares concurrent registration and retries after its platform call fails',
    () async {
      final messaging = MethodChannelFirebaseMessaging(app: app);

      final first = messaging.registerBackgroundMessageHandler(
        _backgroundHandler,
      );
      await pumpEventQueue();
      final concurrent = messaging.registerBackgroundMessageHandler(
        _backgroundHandler,
      );
      await pumpEventQueue();

      expect(
        attempts,
        1,
        reason: 'concurrent calls must share one platform call',
      );
      firstPlatformCall.complete();
      await expectLater(first, throwsA(isA<PlatformException>()));
      await expectLater(concurrent, throwsA(isA<PlatformException>()));

      // A later registration must start a fresh platform call after failure.
      await messaging.registerBackgroundMessageHandler(_backgroundHandler);
      expect(attempts, 2, reason: 'failed registration must be retried');
    },
  );
}

Future<void> _backgroundHandler(RemoteMessage message) async {}
