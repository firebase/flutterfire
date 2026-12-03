// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_auth_web/src/firebase_auth_web_multi_factor.dart';
import 'package:firebase_auth_web/src/interop/auth_interop.dart'
    as auth_interop;
import 'package:firebase_auth_web/src/interop/multi_factor.dart'
    as multi_factor_interop;
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_js_sdk.dart';

void main() {
  /// Installs the JS SDK, where `TotpMultiFactorGenerator.generateSecret()`
  /// runs [generateSecret].
  void stubSdk({required JSPromise Function() generateSecret}) {
    final totpMultiFactorGenerator = JSObject();
    totpMultiFactorGenerator['generateSecret'] =
        ((JSAny? session) => generateSecret()).toJS;

    final auth = stubFirebaseAuthJsSdk();
    auth['TotpMultiFactorGenerator'] = totpMultiFactorGenerator;
  }

  MultiFactorSessionWeb multiFactorSession() => MultiFactorSessionWeb(
    'web',
    multi_factor_interop.MultiFactorSession.fromJsObject(
      JSObject() as auth_interop.MultiFactorSessionJsImpl,
    ),
  );

  group('TotpMultiFactorGeneratorWeb.generateSecret', () {
    test('maps a Firebase Auth error to FirebaseAuthException', () async {
      stubSdk(
        generateSecret: () => rejectWith(
          jsError(
            'Firebase: Error (auth/requires-recent-login).',
            code: 'auth/requires-recent-login',
          ),
        ),
      );

      await expectLater(
        TotpMultiFactorGeneratorWeb().generateSecret(multiFactorSession()),
        throwsA(
          isA<FirebaseAuthException>().having(
            (e) => e.code,
            'code',
            'requires-recent-login',
          ),
        ),
      );
    });
  });
}
