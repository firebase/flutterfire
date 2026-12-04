// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_app_check_platform_interface/firebase_app_check_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show AppCheckTokenProvider;

/// Hands out the App Check tokens of [app].
///
/// Each member forwards to the web App Check delegate, so it returns and
/// throws what `FirebaseAppCheck` does on web.
///
/// `FirebaseAppCheckWeb.registerWith` registers it as the app's
/// [AppCheckTokenProvider]. Resolved per app through
/// `app.getService<AppCheckTokenProvider>()`; not for app code.
class FirebaseAppCheckWebTokenProvider implements AppCheckTokenProvider {
  /// Creates the provider for [app].
  FirebaseAppCheckWebTokenProvider(this.app);

  /// The app whose App Check instance supplies the token.
  final FirebaseApp app;

  // Every web delegate for an app shares its activated JS instance, so this
  // sees the activation the app did through FirebaseAppCheck.
  FirebaseAppCheckPlatform get _appCheck =>
      FirebaseAppCheckPlatform.instanceFor(app: app);

  @override
  Future<String?> getToken([bool? forceRefresh]) =>
      _appCheck.getToken(forceRefresh ?? false);

  @override
  Future<String> getLimitedUseToken() => _appCheck.getLimitedUseToken();

  // The delegate's stream is the one FirebaseAppCheck's listeners share for
  // the app, so it lasts until the last of them all cancels.
  @override
  Stream<String?> get onTokenChange => _appCheck.onTokenChange;
}
