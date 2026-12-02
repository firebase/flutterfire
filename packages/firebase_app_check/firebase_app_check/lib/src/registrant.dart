// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_app_check_platform_interface/firebase_app_check_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show AppCheckTokenProvider, registerFirebaseServiceFactory;

/// Registers App Check as the [AppCheckTokenProvider] of every app.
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
      dispose: (provider) =>
          (provider as FirebaseAppCheckTokenProvider)._dispose(),
    );
  }
}

/// Hands out the App Check tokens of [app].
///
/// Each member forwards to the platform delegate that [FirebaseAppCheck] uses
/// for the app, so it returns and throws what the [FirebaseAppCheck] member
/// of the same name does.
///
/// It does not go through [FirebaseAppCheck] itself. Creating that registers
/// it as a service of the app, and other packages read
/// `app.getService<FirebaseAppCheck>()` as a sign that the app uses App Check.
///
/// Resolved per app through `app.getService<AppCheckTokenProvider>()`; not for
/// app code.
class FirebaseAppCheckTokenProvider implements AppCheckTokenProvider {
  /// Creates the provider for [app].
  FirebaseAppCheckTokenProvider(this.app);

  /// The app whose App Check instance supplies the token.
  final FirebaseApp app;

  // Set on first use, so that an app whose provider is never asked for a
  // token gets no delegate from here.
  FirebaseAppCheckPlatform? _delegate;

  // The platform keeps one delegate per app, so this is the one
  // FirebaseAppCheck uses and it sees the activation the app did there.
  FirebaseAppCheckPlatform get _appCheck =>
      _delegate ??= FirebaseAppCheckPlatform.instanceFor(app: app);

  // Both are async so that an error always arrives through the returned
  // Future, as the contract says, and is never thrown by the call itself.
  @override
  Future<String?> getToken([bool? forceRefresh]) async =>
      _appCheck.getToken(forceRefresh ?? false);

  @override
  Future<String> getLimitedUseToken() async => _appCheck.getLimitedUseToken();

  @override
  Stream<String?> get onTokenChange => _appCheck.onTokenChange;

  // Runs when the app is deleted. Disposes the delegate this provider used,
  // unless the app has a FirebaseAppCheck: that one disposes the delegate it
  // shares with this provider, and the delegate must not be disposed twice.
  Future<void> _dispose() async {
    final delegate = _delegate;
    _delegate = null;
    if (delegate == null || app.getService<FirebaseAppCheck>() != null) {
      return;
    }
    await delegate.dispose();
  }
}
