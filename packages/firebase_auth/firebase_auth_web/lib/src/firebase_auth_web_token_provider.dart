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

/// Hands out the ID token and uid of the user signed in to the JS Auth
/// instance of [app].
///
/// `FirebaseAuthWeb.registerWith` registers it as the app's
/// [AuthTokenProvider]. Resolved per app through
/// `app.getService<AuthTokenProvider>()`; not for app code.
class FirebaseAuthWebTokenProvider implements AuthTokenProvider {
  /// Creates the provider for [app].
  FirebaseAuthWebTokenProvider(this.app);

  /// The app whose Auth instance supplies the token.
  final FirebaseApp app;

  // Numbers the change-stream listeners, so each has its own key for the
  // hot-restart cleanup in [onIdTokenChange].
  static int _changeListeners = 0;

  // The JS Auth instance exists since Firebase.initializeApp: the web plugin
  // initializes it there and waits for the restored user.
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

  // The uid the JS SDK reports through `onIdTokenChanged`: the current user
  // first, then every sign-in, sign-out and token refresh.
  //
  // Each listener of the stream has its own JS listener for as long as it
  // listens, so each gets the current user first. The stream does not reuse
  // the one `FirebaseAuthWeb` shares with the app, as that one ends when the
  // app's last listener cancels.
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
