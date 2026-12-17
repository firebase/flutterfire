// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:firebase_app_check/src/registrant.dart';
import 'package:firebase_app_check_platform_interface/firebase_app_check_platform_interface.dart';
// ignore: implementation_imports
import 'package:firebase_app_check_platform_interface/src/pigeon/messages.pigeon.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show AppCheckTokenProvider;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import './mock.dart';

// The native calls behind getToken and getLimitedUseToken.
const _getToken =
    'dev.flutter.pigeon.firebase_app_check_platform_interface.FirebaseAppCheckHostApi.getToken';
const _getLimitedUseToken =
    'dev.flutter.pigeon.firebase_app_check_platform_interface.FirebaseAppCheckHostApi.getLimitedUseAppCheckToken';
const _codec = FirebaseAppCheckHostApi.pigeonChannelCodec;

// A native error, as Pigeon sends it.
List<Object?> _nativeError(String code, [String? message]) => [
  code,
  message,
  null,
];

void main() {
  setupFirebaseAppCheckMocks();

  late _FakeFirebaseAppCheckPlatform platform;
  var appCount = 0;

  setUpAll(() async {
    await Firebase.initializeApp();
    FirebaseAppCheckRegistrant.registerWith();
  });

  setUp(
    () => FirebaseAppCheckPlatform.instance = platform =
        _FakeFirebaseAppCheckPlatform(),
  );

  tearDown(() => platform.close());

  // What native answers to the two token calls, and the calls it received.
  late List<Object?> nativeReply;
  final nativeCalls = <String>[];

  setUp(() {
    nativeReply = [null];
    nativeCalls.clear();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler(_getToken, (ByteData? message) async {
      final [appName, forceRefresh] =
          _codec.decodeMessage(message)! as List<Object?>;
      nativeCalls.add('getToken($appName, $forceRefresh)');
      return _codec.encodeMessage(nativeReply);
    });
    messenger.setMockMessageHandler(_getLimitedUseToken, (
      ByteData? message,
    ) async {
      final [appName] = _codec.decodeMessage(message)! as List<Object?>;
      nativeCalls.add('getLimitedUseToken($appName)');
      return _codec.encodeMessage(nativeReply);
    });
  });

  tearDown(() {
    for (final channel in [_getToken, _getLimitedUseToken]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(channel, null);
    }
  });

  Future<FirebaseApp> newApp() => Firebase.initializeApp(
    name: 'token-provider-${appCount++}',
    options: const FirebaseOptions(
      appId: '1:1234567890:ios:42424242424242',
      apiKey: '123',
      projectId: '123',
      messagingSenderId: '1234567890',
    ),
  );

  group('$FirebaseAppCheckRegistrant', () {
    test(
      'registers an AppCheckTokenProvider before the app uses App Check',
      () async {
        final app = await newApp();

        final provider = app.getService<AppCheckTokenProvider>();

        expect(provider, isA<FirebaseAppCheckTokenProvider>());
        expect(app.getService<AppCheckTokenProvider>(), same(provider));
        expect(nativeCalls, isEmpty);
        expect(platform.delegates, 0);
      },
    );
  });

  group('$FirebaseAppCheckTokenProvider', () {
    group('getToken', () {
      test('is the App Check token', () async {
        final app = await newApp();
        nativeReply = ['app-check-token'];

        final token = await FirebaseAppCheckTokenProvider(app).getToken();

        expect(token, 'app-check-token');
        expect(nativeCalls, ['getToken(${app.name}, false)']);
      });

      test('is null when App Check has no token', () async {
        final app = await newApp();

        expect(await FirebaseAppCheckTokenProvider(app).getToken(), isNull);
      });

      test('passes forceRefresh through', () async {
        final app = await newApp();
        nativeReply = ['fresh-token'];

        final token = await FirebaseAppCheckTokenProvider(app).getToken(true);

        expect(token, 'fresh-token');
        expect(nativeCalls, ['getToken(${app.name}, true)']);
      });

      test("propagates App Check's exception before activate()", () async {
        final app = await newApp();
        nativeReply = _nativeError(
          'firebase_app_check',
          'No AppCheckProvider installed.',
        );

        await expectLater(
          FirebaseAppCheckTokenProvider(app).getToken(),
          throwsA(
            isA<FirebaseException>()
                .having((e) => e.plugin, 'plugin', 'firebase_app_check')
                .having(
                  (e) => e.message,
                  'message',
                  'No AppCheckProvider installed.',
                ),
          ),
        );
      });

      test('does not create the FirebaseAppCheck instance', () async {
        final app = await newApp();
        nativeReply = ['app-check-token'];

        await FirebaseAppCheckTokenProvider(app).getToken();

        expect(platform.delegates, 0);
      });
    });

    group('getLimitedUseToken', () {
      test('is a limited-use token', () async {
        final app = await newApp();
        nativeReply = ['limited-use-token'];

        final token = await FirebaseAppCheckTokenProvider(
          app,
        ).getLimitedUseToken();

        expect(token, 'limited-use-token');
        expect(nativeCalls, ['getLimitedUseToken(${app.name})']);
        expect(platform.delegates, 0);
      });

      test("propagates App Check's exception", () async {
        final app = await newApp();
        nativeReply = _nativeError('firebase_app_check', 'Too many attempts.');

        await expectLater(
          FirebaseAppCheckTokenProvider(app).getLimitedUseToken(),
          throwsA(
            isA<FirebaseException>()
                .having((e) => e.plugin, 'plugin', 'firebase_app_check')
                .having((e) => e.message, 'message', 'Too many attempts.'),
          ),
        );
      });
    });

    test('onTokenChange is each token App Check reports', () async {
      final app = await newApp();
      final tokens = <String?>[];
      final subscription = FirebaseAppCheckTokenProvider(
        app,
      ).onTokenChange.listen(tokens.add);
      addTearDown(subscription.cancel);

      platform.tokenChanges
        ..add('first-token')
        ..add('second-token');
      await pumpEventQueue();

      expect(tokens, ['first-token', 'second-token']);
    });
  });
}

class _FakeFirebaseAppCheckPlatform extends FirebaseAppCheckPlatform {
  _FakeFirebaseAppCheckPlatform() : super();

  // How many times an instance was asked for.
  int delegates = 0;

  @override
  FirebaseAppCheckPlatform delegateFor({required FirebaseApp app}) {
    delegates++;
    return this;
  }

  @override
  Future<void> dispose() async {}

  @override
  FirebaseAppCheckPlatform setInitialValues() => this;

  final tokenChanges = StreamController<String?>.broadcast();

  @override
  Stream<String?> get onTokenChange => tokenChanges.stream;

  Future<void> close() => tokenChanges.close();
}
