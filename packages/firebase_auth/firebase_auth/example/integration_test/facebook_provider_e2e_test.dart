// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'test_utils.dart';

/// Implemented by `example/ios/Runner/AuthCallbackURLTestChannel.m`.
const _channel = MethodChannel('tests/auth_callback_url');

const _appName = 'facebook-provider-test';

/// The client ID whose reversed scheme the example's Info.plist registers. The
/// SDK terminates the app when it opens the web flow without such a scheme.
const _registeredClientId =
    '406099696497-134k3722m01rtrsklhf3b7k8sqa5r7in.apps.googleusercontent.com';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Unless the app uses the Auth emulator, the native SDK terminates the
  // process when an OAuthProvider is created for Facebook. The rest of the
  // suite connects [DEFAULT] to the emulator, so these tests use a named app.
  group('FacebookAuthProvider', () {
    Future<FirebaseAuth> initializeNamedApp() async {
      final app = await Firebase.initializeApp(
        name: _appName,
        options: Firebase.app().options.copyWith(
          iosClientId: _registeredClientId,
        ),
      );
      return FirebaseAuth.instanceFor(app: app);
    }

    Future<FirebaseAuth> initializeNamedAppWithEmulator() async {
      final auth = await initializeNamedApp();
      await auth.useAuthEmulator(testEmulatorHost, testEmulatorPort);
      return auth;
    }

    Future<User> signInAnonymously(FirebaseAuth auth) async {
      final user = (await auth.signInAnonymously()).user;
      if (user == null) {
        fail('No user after signing in anonymously');
      }
      return user;
    }

    tearDown(() async {
      final namedApps = Firebase.apps.where((app) => app.name == _appName);
      for (final app in namedApps.toList()) {
        await FirebaseAuth.instanceFor(app: app).signOut();
        await app.delete();
      }
    });

    group('without the Auth emulator', () {
      /// Signs a user in through the emulator, then recreates the app. The user
      /// is restored from the keychain, but the new native `Auth` instance does
      /// not use the emulator.
      Future<User> signedInUser() async {
        final emulatorAuth = await initializeNamedAppWithEmulator();
        await signInAnonymously(emulatorAuth);
        await emulatorAuth.app.delete();

        final user = (await initializeNamedApp()).currentUser;
        if (user == null) {
          fail('The user was not restored');
        }
        return user;
      }

      Matcher throwsFacebookError(String code, String supportedMethod) =>
          throwsA(
            isA<FirebaseAuthException>()
                .having((e) => e.code, 'code', code)
                .having(
                  (e) => e.message,
                  'message',
                  allOf(
                    contains('Facebook SDK'),
                    contains("'$supportedMethod()'"),
                  ),
                ),
          );

      test('signInWithProvider() throws instead of crashing', () async {
        final auth = await initializeNamedApp();
        await expectLater(
          auth.signInWithProvider(FacebookAuthProvider()),
          throwsFacebookError('sign-in-failure', 'signInWithCredential'),
        );
      });

      test('linkWithProvider() throws instead of crashing', () async {
        final user = await signedInUser();
        await expectLater(
          user.linkWithProvider(FacebookAuthProvider()),
          throwsFacebookError('provider-link-failure', 'linkWithCredential'),
        );
      });

      test('reauthenticateWithProvider() throws instead of crashing', () async {
        final user = await signedInUser();
        await expectLater(
          user.reauthenticateWithProvider(FacebookAuthProvider()),
          throwsFacebookError(
            'reauthentication-failure',
            'reauthenticateWithCredential',
          ),
        );
      });
    });

    group('with the Auth emulator', () {
      /// Expects [flow] to open the web flow, then closes it as a user would.
      Future<void> expectOpensWebFlow(
        Future<UserCredential> Function() flow,
      ) async {
        final result = expectLater(
          flow(),
          throwsA(
            isA<FirebaseAuthException>().having(
              (e) => e.code,
              'code',
              'web-context-cancelled',
            ),
          ),
        );
        await _channel.invokeMethod<void>('cancelWebFlow');
        await result;
      }

      test('signInWithProvider() opens the web flow', () async {
        final auth = await initializeNamedAppWithEmulator();
        await expectOpensWebFlow(
          () => auth.signInWithProvider(FacebookAuthProvider()),
        );
      });

      test('linkWithProvider() opens the web flow', () async {
        final auth = await initializeNamedAppWithEmulator();
        final user = await signInAnonymously(auth);
        await expectOpensWebFlow(
          () => user.linkWithProvider(FacebookAuthProvider()),
        );
      });

      test('reauthenticateWithProvider() opens the web flow', () async {
        final auth = await initializeNamedAppWithEmulator();
        final user = await signInAnonymously(auth);
        await expectOpensWebFlow(
          () => user.reauthenticateWithProvider(FacebookAuthProvider()),
        );
      });
    });
  }, skip: kIsWeb || defaultTargetPlatform != TargetPlatform.iOS);
}
