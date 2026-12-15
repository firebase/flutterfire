// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show AppCheckTokenProvider, registerFirebaseServiceFactory;

/// Registers [FirebaseAppCheck] as the [AppCheckTokenProvider] of every app.
///
/// Flutter calls [registerWith] at startup on Android, Apple platforms and
/// Windows, through `dartPluginClass` in pubspec.yaml. On web,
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

/// The [AppCheckTokenProvider] backed by [FirebaseAppCheck].
///
/// Each member forwards to the [FirebaseAppCheck] member of the same name, so
/// it returns and throws what that member does.
class FirebaseAppCheckTokenProvider implements AppCheckTokenProvider {
  /// Creates the provider for [app].
  FirebaseAppCheckTokenProvider(this.app);

  /// The app whose [FirebaseAppCheck] instance supplies the token.
  final FirebaseApp app;

  // Creates and registers the app's FirebaseAppCheck instance when the app
  // has not done so yet.
  FirebaseAppCheck get _appCheck => FirebaseAppCheck.instanceFor(app: app);

  // Both are async, so that every error is reported through the returned
  // Future.
  @override
  Future<String?> getToken([bool? forceRefresh]) async =>
      _appCheck.getToken(forceRefresh);

  @override
  Future<String> getLimitedUseToken() async => _appCheck.getLimitedUseToken();

  @override
  Stream<String?> get onTokenChange => _appCheck.onTokenChange;
}
