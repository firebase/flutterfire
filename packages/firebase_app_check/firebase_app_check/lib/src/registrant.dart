// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show AppCheckTokenProvider, registerFirebaseServiceFactory;

/// Registers [FirebaseAppCheck] as the [AppCheckTokenProvider] of every app.
///
/// The Flutter plugin registrant calls [registerWith] before `main` on
/// Android, Apple platforms and Windows (see `dartPluginClass` in
/// pubspec.yaml), so other Firebase packages can ask an app for an App Check
/// token before the app has used [FirebaseAppCheck] itself.
/// `firebase_app_check_web` registers its own provider.
class FirebaseAppCheckRegistrant {
  // Not meant to be instantiated.
  FirebaseAppCheckRegistrant._();

  /// Registers the [AppCheckTokenProvider] factory with [FirebaseApp].
  static void registerWith() {
    registerFirebaseServiceFactory<AppCheckTokenProvider>(
      FirebaseAppCheckTokenProvider.new,
    );
  }
}

/// Hands out [FirebaseAppCheck]'s tokens for [app].
///
/// Each member forwards to the [FirebaseAppCheck] member of the same name, so
/// it returns and throws what that member does.
///
/// Resolved per app through `app.getService<AppCheckTokenProvider>()`; not for
/// app code.
class FirebaseAppCheckTokenProvider implements AppCheckTokenProvider {
  /// Creates the provider for [app].
  FirebaseAppCheckTokenProvider(this.app);

  /// The app whose App Check instance supplies the token.
  final FirebaseApp app;

  // Creating the App Check instance here is what the app would do itself.
  // It also registers FirebaseAppCheck as a service of the app, so
  // `app.getService<FirebaseAppCheck>()` returns it from then on. Until the
  // app activates App Check, token requests fail on Android and web.
  FirebaseAppCheck get _appCheck => FirebaseAppCheck.instanceFor(app: app);

  // Both are async so that an error always arrives through the returned
  // Future, as the contract says, and is never thrown by the call itself.
  @override
  Future<String?> getToken([bool? forceRefresh]) async =>
      _appCheck.getToken(forceRefresh);

  @override
  Future<String> getLimitedUseToken() async => _appCheck.getLimitedUseToken();

  @override
  Stream<String?> get onTokenChange => _appCheck.onTokenChange;
}
