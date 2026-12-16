// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:ui' as ui;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_messaging/src/registrant.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  test(
    'a provider read does not drop events the app has not listened for',
    () async {
      final app = await Firebase.initializeApp();
      const name = 'plugins.flutter.io/firebase_messaging';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel(name),
            (call) async => call.method == 'Messaging#getCachedToken'
                ? <String, String?>{'token': 'cached'}
                : null,
          );

      // Native sent this before Dart had a handler on the channel.
      ui.channelBuffers.push(
        name,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('Messaging#onRegistered', 'fid-1'),
        ),
        (_) {},
      );

      // Another package asks for the token.
      final token = await FirebaseMessagingTokenProvider(app).getFcmToken();
      await pumpEventQueue();

      // Only now does the app subscribe.
      final received = <String>[];
      FirebaseMessaging.instance.onRegistered.listen(received.add);
      await pumpEventQueue();

      expect(token, 'cached');
      expect(received, ['fid-1']);
    },
  );
}
