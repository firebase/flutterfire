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
  group(
    'FacebookAuthProvider',
    () {
      late FirebaseApp app;
      late FirebaseAuth auth;

      Future<void> initializeNamedApp() async {
        app = await Firebase.initializeApp(
          name: _appName,
          options: Firebase.app().options.copyWith(
            iosClientId: _registeredClientId,
          ),
        );
        auth = FirebaseAuth.instanceFor(app: app);
      }

      Future<void> useEmulator() =>
          auth.useAuthEmulator(testEmulatorHost, testEmulatorPort);

      setUp(initializeNamedApp);

      tearDown(() async {
        await auth.signOut();
        await app.delete();
      });

      group('without the Auth emulator', () {
        /// Signs a user in through the emulator, then recreates the app. The user
        /// is restored from the keychain, but the new native `Auth` instance does
        /// not use the emulator.
        Future<User> signedInUser() async {
          await useEmulator();
          await auth.signInAnonymously();
          await app.delete();
          await initializeNamedApp();
          return auth.currentUser!;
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

        test(
          'reauthenticateWithProvider() throws instead of crashing',
          () async {
            final user = await signedInUser();
            await expectLater(
              user.reauthenticateWithProvider(FacebookAuthProvider()),
              throwsFacebookError(
                'reauthentication-failure',
                'reauthenticateWithCredential',
              ),
            );
          },
        );
      });

      group('with the Auth emulator', () {
        setUp(useEmulator);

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
          await expectOpensWebFlow(
            () => auth.signInWithProvider(FacebookAuthProvider()),
          );
        });

        test('linkWithProvider() opens the web flow', () async {
          final user = (await auth.signInAnonymously()).user!;
          await expectOpensWebFlow(
            () => user.linkWithProvider(FacebookAuthProvider()),
          );
        });

        test('reauthenticateWithProvider() opens the web flow', () async {
          final user = (await auth.signInAnonymously()).user!;
          await expectOpensWebFlow(
            () => user.reauthenticateWithProvider(FacebookAuthProvider()),
          );
        });
      });
    },
    skip: kIsWeb || defaultTargetPlatform != TargetPlatform.iOS,
  );
}
