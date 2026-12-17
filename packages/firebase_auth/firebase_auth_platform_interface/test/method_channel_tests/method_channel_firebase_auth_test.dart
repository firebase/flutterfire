// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_auth_platform_interface/src/method_channel/method_channel_firebase_auth.dart';
import 'package:firebase_auth_platform_interface/src/pigeon/messages.pigeon.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../mock.dart';

void main() {
  setupFirebaseAuthMocks();

  late FirebaseApp app;
  late MethodChannelFirebaseAuth auth;

  group('$MethodChannelFirebaseAuth()', () {
    setUpAll(() async {
      app = await Firebase.initializeApp();
      auth = MethodChannelFirebaseAuth(app: app);
    });

    group('setSettings()', () {
      test(
        'throws if migrateCurrentUser is set without a userAccessGroup',
        () async {
          await expectLater(
            () => auth.setSettings(migrateCurrentUser: true),
            throwsA(
              isA<ArgumentError>().having(
                (e) => e.message,
                'message',
                contains('userAccessGroup'),
              ),
            ),
          );
        },
      );

      test('throws if only one of phoneNumber & smsCode is set', () async {
        await expectLater(
          () => auth.setSettings(phoneNumber: '5555555555'),
          throwsArgumentError,
        );
      });
    });

    group('getIdTokenForApp()', () {
      const channel = BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.firebase_auth_platform_interface.FirebaseAuthUserHostApi.getIdToken',
        FirebaseAuthUserHostApi.pigeonChannelCodec,
      );

      // What native answers, and the calls it received.
      late List<Object?> reply;
      final calls = <(AuthPigeonFirebaseApp, bool)>[];

      setUp(() {
        calls.clear();
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(channel, (message) async {
              final arguments = message! as List<Object?>;
              calls.add((
                arguments[0]! as AuthPigeonFirebaseApp,
                arguments[1]! as bool,
              ));
              return reply;
            });
      });

      tearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(channel, null),
      );

      test('returns the token of the signed-in user', () async {
        reply = [InternalIdTokenResult(token: 'id-token')];

        final token = await FirebaseAuthPlatform.getIdTokenForApp(app, false);

        expect(token, 'id-token');
        final (pigeonApp, forceRefresh) = calls.single;
        expect(pigeonApp.appName, app.name);
        expect(pigeonApp.tenantId, isNull);
        expect(pigeonApp.customAuthDomain, isNull);
        expect(forceRefresh, isFalse);
      });

      test('passes forceRefresh through', () async {
        reply = [InternalIdTokenResult(token: 'fresh-token')];

        final token = await FirebaseAuthPlatform.getIdTokenForApp(app, true);

        expect(token, 'fresh-token');
        expect(calls.single.$2, isTrue);
      });

      test('returns null when no user is signed in', () async {
        // The code native reports on Android, then on Apple platforms.
        for (final code in ['NO_CURRENT_USER', 'no-current-user']) {
          reply = [code, 'No user currently signed in.', null];

          expect(
            await FirebaseAuthPlatform.getIdTokenForApp(app, false),
            isNull,
          );
        }
      });

      test('throws a FirebaseAuthException for another error', () async {
        reply = ['ERROR_USER_TOKEN_EXPIRED', 'The token has expired.', null];

        await expectLater(
          FirebaseAuthPlatform.getIdTokenForApp(app, false),
          throwsA(
            isA<FirebaseAuthException>().having(
              (e) => e.code,
              'code',
              'user-token-expired',
            ),
          ),
        );
      });

      test(
        "sends the tenant ID and auth domain of the app's instance",
        () async {
          reply = [InternalIdTokenResult(token: 'id-token')];
          MethodChannelFirebaseAuth.methodChannelFirebaseAuthInstances[app
                  .name] =
              auth;
          addTearDown(() {
            MethodChannelFirebaseAuth.methodChannelFirebaseAuthInstances.remove(
              app.name,
            );
            auth
              ..tenantId = null
              ..customAuthDomain = null;
          });
          auth
            ..tenantId = 'tenant-1'
            ..customAuthDomain = 'auth.example.com';

          await FirebaseAuthPlatform.getIdTokenForApp(app, false);

          final (pigeonApp, _) = calls.single;
          expect(pigeonApp.tenantId, 'tenant-1');
          expect(pigeonApp.customAuthDomain, 'auth.example.com');
        },
      );
    });
  });
}
