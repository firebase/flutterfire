// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_auth_web/src/firebase_auth_web_token_provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show FirebasePlatform;
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_js_sdk.dart';

void main() {
  late _FakeJsAuth jsAuth;
  late FirebaseAuthWebTokenProvider provider;

  setUpAll(() => FirebasePlatform.instance = FakeFirebase());

  setUp(() {
    jsAuth = _FakeJsAuth();
    final fake = jsAuth.jsObject;
    stubFirebaseAuthJsSdk()['initializeAuth'] =
        ((JSAny? app, JSAny? options) => fake).toJS;
    provider = FirebaseAuthWebTokenProvider(Firebase.app());
  });

  group('uid', () {
    test('is null when nobody is signed in', () {
      expect(provider.uid, isNull);
    });

    test("is the signed-in user's uid", () {
      jsAuth.signIn('alice');

      expect(provider.uid, 'alice');
    });
  });

  group('onIdTokenChange', () {
    test('is the uid of each user the JS SDK reports', () async {
      final uids = <String?>[];
      final subscription = provider.onIdTokenChange.listen(uids.add);
      addTearDown(subscription.cancel);

      // The second event is a token refresh: the uid repeats.
      jsAuth.idTokenListeners.single
        ..report('alice')
        ..report('alice')
        ..report(null);
      await pumpEventQueue();

      expect(uids, ['alice', 'alice', null]);
    });

    test(
      'gives every listener its own JS listener, while it listens',
      () async {
        final stream = provider.onIdTokenChange;
        expect(jsAuth.idTokenListeners, isEmpty);

        final first = stream.listen((_) {});
        final second = stream.listen((_) {});
        expect(jsAuth.idTokenListeners, hasLength(2));

        await first.cancel();
        expect(jsAuth.idTokenListeners, hasLength(1));
        await second.cancel();
        expect(jsAuth.idTokenListeners, isEmpty);
      },
    );

    test('outlives another stream of the same provider', () async {
      // The app's own Auth listeners come and go; they must not end a
      // stream another package still holds.
      final first = provider.onIdTokenChange.listen((_) {});
      final uids = <String?>[];
      final second = provider.onIdTokenChange.listen(uids.add);
      addTearDown(second.cancel);

      await first.cancel();
      jsAuth.idTokenListeners.single.report('alice');
      await pumpEventQueue();

      expect(uids, ['alice']);
    });

    test("reports the JS SDK's error as a FirebaseAuthException", () async {
      final errors = <Object>[];
      final subscription = provider.onIdTokenChange.listen(
        (_) {},
        onError: errors.add,
      );
      addTearDown(subscription.cancel);

      jsAuth.idTokenListeners.single.fail(
        jsError(
          'Firebase: Error (auth/network-request-failed).',
          code: 'auth/network-request-failed',
        ),
      );
      await pumpEventQueue();

      expect(
        errors.single,
        isA<FirebaseAuthException>().having(
          (e) => e.code,
          'code',
          'network-request-failed',
        ),
      );
    });

    test('a hot restart can drop the JS listener it leaves behind', () async {
      Iterable<String> windowKeys() => _windowKeys.where(
        (key) => key.startsWith(
          'flutterfire-[DEFAULT]_tokenProvider_onIdTokenChange-',
        ),
      );
      expect(windowKeys(), isEmpty);

      final subscription = provider.onIdTokenChange.listen((_) {});
      expect(windowKeys(), hasLength(1));

      // What the next run does with the key it finds on `window`.
      globalContext.callMethod<JSAny?>(windowKeys().single.toJS);
      expect(jsAuth.idTokenListeners, isEmpty);

      await subscription.cancel();
      expect(windowKeys(), isEmpty);
    });
  });
}

List<String> get _windowKeys => globalContext
    .getProperty<JSObject>('Object'.toJS)
    .callMethod<JSArray<JSString>>('keys'.toJS, globalContext)
    .toDart
    .map((key) => key.toDart)
    .toList();

JSObject _jsUser(String uid) => JSObject()..['uid'] = uid.toJS;

/// Stands in for the JS `Auth` object: records the listeners installed on it
/// and lets a test report users and errors to them.
class _FakeJsAuth {
  _FakeJsAuth() {
    jsObject['app'] = JSObject()..['name'] = '[DEFAULT]'.toJS;
    jsObject['currentUser'] = null;
    jsObject['onIdTokenChanged'] = _installInto(idTokenListeners);
  }

  final JSObject jsObject = JSObject();
  final List<_JsListener> idTokenListeners = [];

  /// Signs in the user with [uid], as far as `currentUser` goes.
  void signIn(String uid) => jsObject['currentUser'] = _jsUser(uid);

  /// A JS function shaped like `onIdTokenChanged`: it records the listener
  /// in [listeners] and returns the function that removes it again.
  JSFunction _installInto(List<_JsListener> listeners) =>
      ((JSFunction next, JSFunction? error) {
        final listener = _JsListener(next, error);
        listeners.add(listener);
        return (() {
          listeners.remove(listener);
        }).toJS;
      }).toJS;
}

class _JsListener {
  _JsListener(this._next, this._error);

  final JSFunction _next;
  final JSFunction? _error;

  /// Reports the user with [uid], or nobody signed in for `null`.
  void report(String? uid) =>
      _next.callAsFunction(null, uid == null ? null : _jsUser(uid));

  void fail(JSObject error) => _error!.callAsFunction(null, error);
}
