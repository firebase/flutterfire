// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:js_interop';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show AuthTokenProvider;
import 'package:firebase_core_web/firebase_core_web_interop.dart'
    as core_interop;

import 'interop/auth.dart' as auth_interop;
import 'utils/web_utils.dart';

/// The [AuthTokenProvider] for web, backed by the app's JS Auth instance.
///
/// Registered by `FirebaseAuthWeb.registerWith`.
class FirebaseAuthWebTokenProvider implements AuthTokenProvider {
  /// Creates the provider for [app].
  FirebaseAuthWebTokenProvider(this.app);

  /// The app whose JS Auth instance supplies the token.
  final FirebaseApp app;

  // Numbers the change-stream listeners, so each has its own key for the
  // hot-restart cleanup in [onIdTokenChange].
  static int _changeListeners = 0;

  // The JS Auth instance exists once Firebase.initializeApp has completed:
  // the web plugin creates it there and waits for the restored user.
  auth_interop.Auth get _auth =>
      auth_interop.getAuthInstance(core_interop.app(app.name));

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async {
    final auth = _auth;
    final user = auth.currentUser;
    if (user == null) {
      return null;
    }
    return guardAuthExceptions(() => user.getIdToken(forceRefresh), auth: auth);
  }

  @override
  String? get uid => _auth.currentUser?.uid;

  // Each listener of the stream gets its own JS `onIdTokenChanged` listener
  // for as long as it listens, so each one receives the current user first.
  // The stream does not reuse the listener `FirebaseAuthWeb` shares with the
  // app, because that one ends when the app's last listener cancels.
  @override
  Stream<String?> get onIdTokenChange {
    return Stream.multi((controller) {
      final auth = _auth;
      // A hot restart keeps the JS SDK and its listeners but not this Dart
      // state. In debug mode the unsubscribe function is kept on `window`
      // under this key, so the next run can drop the listener this one left
      // behind.
      final key =
          'flutterfire-${app.name}_tokenProvider_onIdTokenChange-'
          '${_changeListeners++}';
      void next(auth_interop.UserJsImpl? user) =>
          controller.add(user?.uid.toDart);
      void error(JSAny error) =>
          controller.addError(getFirebaseAuthException(error, auth));

      core_interop.unsubscribeWindowsListener(key);
      final unsubscribe = auth.jsObject.onIdTokenChanged(next.toJS, error.toJS);
      core_interop.setWindowsListener(key, unsubscribe);

      controller.onCancel = () {
        unsubscribe.callAsFunction();
        core_interop.removeWindowsListener(key);
      };
    });
  }
}
