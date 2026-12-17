// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Registered by `FLTFirebaseAuthPlugin` on iOS.
///
/// `OAuthProvider.getCredentialWith` is a Swift method, so the test feeds a
/// disabled-user error through this channel instead of opening Google's page.
const _channel = MethodChannel(
  'plugins.flutter.io/firebase_auth/provider_sign_in_test',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('signInWithProvider()', () {
    test(
      'reports the Firebase error code when the provider sign-in fails',
      () async {
        addTearDown(() => _channel.invokeMethod<void>('clear'));
        await _channel.invokeMethod<void>('stubUserDisabled');

        await expectLater(
          FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider()),
          throwsA(
            isA<FirebaseAuthException>().having(
              (e) => e.code,
              'code',
              'user-disabled',
            ),
          ),
        );
      },
      skip: kIsWeb || defaultTargetPlatform != TargetPlatform.iOS,
    );
  });
}
