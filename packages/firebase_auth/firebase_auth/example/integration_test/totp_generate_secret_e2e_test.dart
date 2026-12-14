// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_utils.dart';

void main() {
  group('TotpMultiFactorGenerator.generateSecret', () {
    test(
      'maps an Auth rejection to FirebaseAuthException',
      () async {
        // Enrollment requires a verified email, so the native SDK rejects this call.
        final credential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
              email: generateRandomEmail(),
              password: testPassword,
            );
        final session = await credential.user!.multiFactor.getSession();

        await expectLater(
          TotpMultiFactorGenerator.generateSecret(session),
          throwsA(
            isA<FirebaseAuthException>().having(
              (e) => e.code,
              'code',
              'unverified-email',
            ),
          ),
        );
      },
      // macOS skipped because it needs a keychain sharing entitlement.
      skip:
          kIsWeb ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS,
    );
  });
}
