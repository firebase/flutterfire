// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'test_utils.dart';

const _safariChannel = MethodChannel('tests/provider_sign_in');
const _callbackChannel = MethodChannel('tests/auth_callback_url');

const _providerTimeout = Duration(seconds: 30);

class _EmulatorAccount {
  const _EmulatorAccount({required this.email, required this.sub});

  final String email;
  final String sub;
}

_EmulatorAccount _account(String prefix) {
  final id = createCryptoRandomString(8);
  return _EmulatorAccount(email: '$prefix-$id@example.com', sub: '$prefix-$id');
}

String _emulatorProviderCallback(
  Uri handler, {
  required String email,
  required String sub,
}) {
  final providerId = handler.queryParameters['providerId']!;
  final eventId = handler.queryParameters['eventId']!;
  final authType = handler.queryParameters['authType'] ?? 'signInWithRedirect';
  final clientId = handler.queryParameters['clientId'];
  final appId = handler.queryParameters['appId'];
  final idToken = Uri.encodeComponent(
    jsonEncode({
      'sub': sub,
      'iss': '',
      'aud': '',
      'exp': 0,
      'iat': 0,
      'email': email,
      'email_verified': true,
    }),
  );
  final urlResponse =
      '${handler.origin}/emulator/auth/handler'
      '?providerId=${Uri.encodeComponent(providerId)}&id_token=$idToken';
  final callback =
      '${handler.origin}/__/auth/callback'
      '?authType=${Uri.encodeComponent(authType)}'
      '&link=${Uri.encodeComponent(urlResponse)}'
      '&eventId=${Uri.encodeComponent(eventId)}';
  final scheme = clientId != null
      ? clientId.split('.').reversed.join('.')
      : 'app-${appId!.replaceAll(':', '-')}';
  return '$scheme://firebaseauth/link?deep_link_id=${Uri.encodeComponent(callback)}';
}

Future<Uri> _waitForHandlerUrl() async {
  final deadline = DateTime.now().add(_providerTimeout);
  while (DateTime.now().isBefore(deadline)) {
    final url = await _safariChannel.invokeMethod<String>('handlerUrl');
    if (url != null && url.isNotEmpty) {
      return Uri.parse(url);
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  fail('The provider flow never opened the Auth emulator handler.');
}

Future<T> _completeProviderFlow<T>(
  Future<T> Function() start, {
  required _EmulatorAccount account,
}) async {
  await _safariChannel.invokeMethod<void>('start');
  final future = start();
  unawaited(future.then<void>((_) {}, onError: (_, __) {}));
  try {
    final handler = await _waitForHandlerUrl();
    final callback = _emulatorProviderCallback(
      handler,
      email: account.email,
      sub: account.sub,
    );
    await _callbackChannel.invokeMethod<void>('openThroughScene', {
      'url': callback,
    });
    await _safariChannel.invokeMethod<void>('dismiss');
    return await future.timeout(_providerTimeout);
  } finally {
    await _safariChannel.invokeMethod<void>('stop');
  }
}

Future<int> _verifyAssertionCount() async {
  return await _safariChannel.invokeMethod<int>('verifyAssertionCount') ?? 0;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('OAuth provider flows', () {
    testWidgets('signInWithProvider returns the emulator user', (tester) async {
      await tester.pumpWidget(const SizedBox());
      final account = _account('signin');

      final credential = await _completeProviderFlow(
        () => FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider()),
        account: account,
      );

      expect(credential.user?.email, account.email);
      expect(FirebaseAuth.instance.currentUser?.email, account.email);
    }, skip: kIsWeb || defaultTargetPlatform != TargetPlatform.iOS);

    testWidgets('signInWithProvider reports user-disabled', (tester) async {
      await tester.pumpWidget(const SizedBox());
      final account = _account('disabled');

      final created = await _completeProviderFlow(
        () => FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider()),
        account: account,
      );
      await emulatorDisableUser(created.user!.uid);
      await FirebaseAuth.instance.signOut();

      await expectLater(
        _completeProviderFlow(
          () => FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider()),
          account: account,
        ),
        throwsA(
          isA<FirebaseAuthException>().having(
            (e) => e.code,
            'code',
            'user-disabled',
          ),
        ),
      );
    }, skip: kIsWeb || defaultTargetPlatform != TargetPlatform.iOS);

    testWidgets('signInWithProvider reports second-factor-required', (
      tester,
    ) async {
      await tester.pumpWidget(const SizedBox());
      final account = _account('mfa');

      final created = await _completeProviderFlow(
        () => FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider()),
        account: account,
      );
      await emulatorEnrollPhoneFactor(created.user!.uid, '+15555550100');
      await FirebaseAuth.instance.signOut();

      try {
        await _completeProviderFlow(
          () => FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider()),
          account: account,
        );
        fail('Expected a multi-factor challenge.');
      } on FirebaseAuthMultiFactorException catch (e) {
        expect(e.code, 'second-factor-required');
        expect(e.resolver.hints, isNotEmpty);
      }
    }, skip: kIsWeb || defaultTargetPlatform != TargetPlatform.iOS);

    testWidgets('linkWithProvider keeps the signed-in user', (tester) async {
      await tester.pumpWidget(const SizedBox());
      final email = generateRandomEmail(prefix: 'link-');
      final account = _account('linked');
      final signedIn = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: testPassword);

      final linked = await _completeProviderFlow(
        () => signedIn.user!.linkWithProvider(GoogleAuthProvider()),
        account: account,
      );

      expect(linked.user?.uid, signedIn.user!.uid);
      expect(
        linked.user?.providerData.map((info) => info.providerId),
        containsAll(['password', 'google.com']),
      );
      expect(await _verifyAssertionCount(), 1);
    }, skip: kIsWeb || defaultTargetPlatform != TargetPlatform.iOS);

    testWidgets('reauthenticateWithProvider keeps the signed-in user', (
      tester,
    ) async {
      await tester.pumpWidget(const SizedBox());
      final account = _account('reauth');
      final signedIn = await _completeProviderFlow(
        () => FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider()),
        account: account,
      );

      final reauthenticated = await _completeProviderFlow(
        () => signedIn.user!.reauthenticateWithProvider(GoogleAuthProvider()),
        account: account,
      );

      expect(reauthenticated.user?.uid, signedIn.user!.uid);
      expect(FirebaseAuth.instance.currentUser?.uid, signedIn.user!.uid);
      expect(await _verifyAssertionCount(), 1);
    }, skip: kIsWeb || defaultTargetPlatform != TargetPlatform.iOS);

    testWidgets('reauthenticateWithProvider reports user-mismatch', (
      tester,
    ) async {
      await tester.pumpWidget(const SizedBox());
      final account = _account('reauth-user');
      final other = _account('reauth-other');
      final signedIn = await _completeProviderFlow(
        () => FirebaseAuth.instance.signInWithProvider(GoogleAuthProvider()),
        account: account,
      );

      await expectLater(
        _completeProviderFlow(
          () => signedIn.user!.reauthenticateWithProvider(GoogleAuthProvider()),
          account: other,
        ),
        throwsA(
          isA<FirebaseAuthException>().having(
            (e) => e.code,
            'code',
            'user-mismatch',
          ),
        ),
      );
      expect(FirebaseAuth.instance.currentUser?.uid, signedIn.user!.uid);
    }, skip: kIsWeb || defaultTargetPlatform != TargetPlatform.iOS);
  });
}
