// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart'
    show FirebaseAuthPlatform;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show AuthTokenProvider, registerFirebaseServiceFactory;

/// Registers [FirebaseAuth] as the [AuthTokenProvider] of every app.
///
/// Flutter calls [registerWith] at startup on Android, Apple platforms and
/// Windows, through `dartPluginClass` in pubspec.yaml. On web,
/// `firebase_auth_web` registers its own provider.
class FirebaseAuthRegistrant {
  // Not meant to be instantiated.
  FirebaseAuthRegistrant._();

  /// Registers the [AuthTokenProvider] factory with [FirebaseApp].
  static void registerWith() {
    registerFirebaseServiceFactory<AuthTokenProvider>(
      FirebaseAuthTokenProvider.new,
    );
  }
}

/// The [AuthTokenProvider] backed by [FirebaseAuth].
///
/// [getIdToken] returns what [User.getIdToken] returns. [uid] forwards to
/// [User.uid], and [onIdTokenChange] to [FirebaseAuth.idTokenChanges].
class FirebaseAuthTokenProvider implements AuthTokenProvider {
  /// Creates the provider for [app].
  FirebaseAuthTokenProvider(this.app);

  /// The app whose signed-in user supplies the token.
  final FirebaseApp app;

  // Creates and registers the app's FirebaseAuth instance when the app has
  // not done so yet.
  FirebaseAuth get _auth => FirebaseAuth.instanceFor(app: app);

  // Asks the native plugin for the token instead of going through
  // FirebaseAuth. Creating the FirebaseAuth instance subscribes to native
  // events, which a background isolate cannot receive: Flutter raises an
  // uncaught error there, and the app can abort. A single request and reply
  // needs no subscription, so it works in every isolate.
  @override
  Future<String?> getIdToken([bool forceRefresh = false]) =>
      FirebaseAuthPlatform.getIdTokenForApp(app, forceRefresh);

  @override
  String? get uid => _auth.currentUser?.uid;

  // Emits the uid on every event, with no `distinct()`. A token refresh
  // repeats the uid, and consumers use that event to fetch the new token.
  @override
  Stream<String?> get onIdTokenChange =>
      _auth.idTokenChanges().map((user) => user?.uid);
}
