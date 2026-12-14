// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_auth_platform_interface/src/method_channel/method_channel_multi_factor.dart';
import 'package:firebase_auth_platform_interface/src/pigeon/messages.pigeon.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _generateSecretChannel =
    'dev.flutter.pigeon.firebase_auth_platform_interface.MultiFactorTotpHostApi.generateSecret';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const codec = MultiFactorTotpHostApi.pigeonChannelCodec;

  void reply(List<Object?> value) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler(_generateSecretChannel, (
          ByteData? message,
        ) async {
          return codec.encodeMessage(value);
        });
  }

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler(_generateSecretChannel, null);
  });

  final generator = MethodChannelTotpMultiFactorGenerator();
  final session = MultiFactorSession('session-id');

  test('returns the secret when the host succeeds', () async {
    reply(<Object?>[
      InternalTotpSecret(
        codeIntervalSeconds: 30,
        codeLength: 6,
        secretKey: 'secret-key',
        hashingAlgorithm: 'SHA1',
      ),
    ]);

    final secret = await generator.generateSecret(session);

    expect(secret.secretKey, 'secret-key');
    expect(secret.codeIntervalSeconds, 30);
    expect(secret.codeLength, 6);
    expect(secret.hashingAlgorithm, 'SHA1');
  });

  test('maps an Android Auth error code to FirebaseAuthException', () async {
    reply(<Object?>[
      'ERROR_REQUIRES_RECENT_LOGIN',
      'This operation is sensitive and requires recent authentication.',
      null,
    ]);

    await expectLater(
      generator.generateSecret(session),
      throwsA(
        isA<FirebaseAuthException>()
            .having((e) => e.code, 'code', 'requires-recent-login')
            .having(
              (e) => e.message,
              'message',
              'This operation is sensitive and requires recent authentication.',
            ),
      ),
    );
  });

  test('maps an already normalized Apple Auth error code', () async {
    reply(<Object?>['requires-recent-login', 'Recent login required.', null]);

    await expectLater(
      generator.generateSecret(session),
      throwsA(
        isA<FirebaseAuthException>().having(
          (e) => e.code,
          'code',
          'requires-recent-login',
        ),
      ),
    );
  });

  test('maps a missing-session host error to FirebaseAuthException', () async {
    reply(<Object?>['generate-secret-failed', 'Session not found', null]);

    await expectLater(
      generator.generateSecret(session),
      throwsA(
        isA<FirebaseAuthException>()
            .having((e) => e.code, 'code', 'generate-secret-failed')
            .having((e) => e.message, 'message', 'Session not found'),
      ),
    );
  });
}
