// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:firebase_messaging_platform_interface/src/method_channel/method_channel_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mock.dart';

void main() {
  setupFirebaseMessagingMocks();

  test('ungated Android event channels reach the platform streams', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final opened = <RemoteMessage>[];
    final tokens = <String>[];
    final registered = <String>[];
    final unregistered = <String>[];
    final subscriptions = <StreamSubscription<Object?>>[
      FirebaseMessagingPlatform.onMessageOpenedApp.stream.listen(opened.add),
      MethodChannelFirebaseMessaging.tokenStreamController.stream.listen(
        tokens.add,
      ),
      MethodChannelFirebaseMessaging.registeredStreamController.stream.listen(
        registered.add,
      ),
      MethodChannelFirebaseMessaging.unregisteredStreamController.stream.listen(
        unregistered.add,
      ),
    ];
    addTearDown(() async {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    });
    await pumpEventQueue();

    await _push(
      MethodChannelFirebaseMessaging.onMessageOpenedAppChannelName,
      <String, dynamic>{
        'messageId': 'opened-1',
        'from': 'topic',
        'data': <String, dynamic>{'k': 'v'},
      },
    );
    await _push(
      MethodChannelFirebaseMessaging.onTokenRefreshChannelName,
      'token-1',
    );
    await _push(
      MethodChannelFirebaseMessaging.onRegisteredChannelName,
      'fid-1',
    );
    await _push(
      MethodChannelFirebaseMessaging.onUnregisteredChannelName,
      'fid-2',
    );
    await pumpEventQueue();

    expect(opened, hasLength(1));
    expect(opened.single.messageId, 'opened-1');
    expect(opened.single.from, 'topic');
    expect(opened.single.data, <String, dynamic>{'k': 'v'});
    expect(tokens, <String>['token-1']);
    expect(registered, <String>['fid-1']);
    expect(unregistered, <String>['fid-2']);
  });
}

Future<void> _push(String channel, Object event) {
  const codec = StandardMethodCodec();
  final reply = Completer<void>();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        channel,
        codec.encodeSuccessEnvelope(event),
        (_) => reply.complete(),
      );
  return reply.future;
}
