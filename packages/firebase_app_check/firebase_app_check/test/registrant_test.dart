// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_app_check/src/registrant.dart';
import 'package:firebase_app_check_platform_interface/firebase_app_check_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show AppCheckTokenProvider;
import 'package:flutter_test/flutter_test.dart';

import './mock.dart';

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
        expect(platform.requests, isEmpty);
      },
    );

    test('disposes the delegate the provider used with the app', () async {
      final app = await newApp();
      await app.getService<AppCheckTokenProvider>()!.getToken();

      await app.delete();

      expect(platform.disposals, 1);
    });

    test('creates no delegate for a provider that is never used', () async {
      final app = await newApp();
      app.getService<AppCheckTokenProvider>();

      await app.delete();

      expect(platform.delegates, 0);
      expect(platform.disposals, 0);
    });

    test(
      'leaves the delegate to FirebaseAppCheck when the app uses it',
      () async {
        // Both share the app's delegate; it must be disposed only once.
        final app = await newApp();
        await app.getService<AppCheckTokenProvider>()!.getToken();
        await FirebaseAppCheck.instanceFor(app: app).getToken();

        await app.delete();

        expect(platform.disposals, 1);
      },
    );
  });

  group('$FirebaseAppCheckTokenProvider', () {
    group('getToken', () {
      test('is the App Check token', () async {
        final app = await newApp();
        platform.token = 'app-check-token';

        final token = await FirebaseAppCheckTokenProvider(app).getToken();

        expect(token, 'app-check-token');
        expect(platform.requests, ['getToken(false)']);
      });

      test('is null when App Check has no token', () async {
        final app = await newApp();

        expect(await FirebaseAppCheckTokenProvider(app).getToken(), isNull);
      });

      test('passes forceRefresh through', () async {
        final app = await newApp();
        platform.token = 'fresh-token';

        final token = await FirebaseAppCheckTokenProvider(app).getToken(true);

        expect(token, 'fresh-token');
        expect(platform.requests, ['getToken(true)']);
      });

      test("propagates App Check's exception before activate()", () async {
        final app = await newApp();
        platform.error = FirebaseException(
          plugin: 'firebase_app_check',
          code: 'no-provider',
          message: 'No AppCheckProvider installed.',
        );

        await expectLater(
          FirebaseAppCheckTokenProvider(app).getToken(),
          throwsA(
            isA<FirebaseException>()
                .having((e) => e.code, 'code', 'no-provider')
                .having(
                  (e) => e.message,
                  'message',
                  'No AppCheckProvider installed.',
                ),
          ),
        );
      });
    });

    group('getLimitedUseToken', () {
      test('is a limited-use token', () async {
        final app = await newApp();
        platform.limitedUseToken = 'limited-use-token';

        final token = await FirebaseAppCheckTokenProvider(
          app,
        ).getLimitedUseToken();

        expect(token, 'limited-use-token');
        expect(platform.requests, ['getLimitedUseToken()']);
      });

      test("propagates App Check's exception", () async {
        final app = await newApp();
        platform.error = FirebaseException(
          plugin: 'firebase_app_check',
          code: 'unknown',
        );

        await expectLater(
          FirebaseAppCheckTokenProvider(app).getLimitedUseToken(),
          throwsA(
            isA<FirebaseException>().having((e) => e.code, 'code', 'unknown'),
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

    test('does not register FirebaseAppCheck for the app', () async {
      // Other packages read a registered FirebaseAppCheck as a sign that the
      // app uses App Check; asking the provider for a token must not set it.
      final app = await newApp();
      final provider = app.getService<AppCheckTokenProvider>()!;

      await provider.getToken();
      await provider.getLimitedUseToken();
      final subscription = provider.onTokenChange.listen((_) {});
      addTearDown(subscription.cancel);

      expect(app.getService<FirebaseAppCheck>(), isNull);
    });
  });
}

class _FakeFirebaseAppCheckPlatform extends FirebaseAppCheckPlatform {
  _FakeFirebaseAppCheckPlatform() : super();

  String? token;
  String limitedUseToken = '';
  Object? error;
  final List<String> requests = [];

  /// How often a delegate was asked for, and how often it was disposed.
  int delegates = 0;
  int disposals = 0;

  @override
  FirebaseAppCheckPlatform delegateFor({required FirebaseApp app}) {
    delegates++;
    return this;
  }

  @override
  Future<void> dispose() async => disposals++;

  @override
  FirebaseAppCheckPlatform setInitialValues() => this;

  @override
  Future<String?> getToken(bool forceRefresh) async {
    requests.add('getToken($forceRefresh)');
    if (error case final error?) {
      throw error;
    }
    return token;
  }

  @override
  Future<String> getLimitedUseToken() async {
    requests.add('getLimitedUseToken()');
    if (error case final error?) {
      throw error;
    }
    return limitedUseToken;
  }

  final tokenChanges = StreamController<String?>.broadcast();

  @override
  Stream<String?> get onTokenChange => tokenChanges.stream;

  Future<void> close() => tokenChanges.close();
}
