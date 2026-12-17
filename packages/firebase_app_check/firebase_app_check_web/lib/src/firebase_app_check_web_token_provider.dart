// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_app_check_platform_interface/firebase_app_check_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show AppCheckTokenProvider;

/// The [AppCheckTokenProvider] for web.
///
/// Each member forwards to the app's [FirebaseAppCheckPlatform], so it
/// returns and throws what `FirebaseAppCheck` does on web.
///
/// Registered by `FirebaseAppCheckWeb.registerWith`.
class FirebaseAppCheckWebTokenProvider implements AppCheckTokenProvider {
  /// Creates the provider for [app].
  FirebaseAppCheckWebTokenProvider(this.app);

  /// The app whose App Check instance supplies the token.
  final FirebaseApp app;

  // Every web delegate of an app shares the app's activated JS instance, so
  // this one sees the activation the app did through FirebaseAppCheck.
  FirebaseAppCheckPlatform get _appCheck =>
      FirebaseAppCheckPlatform.instanceFor(app: app);

  @override
  Future<String?> getToken([bool? forceRefresh]) async =>
      _appCheck.getToken(forceRefresh ?? false);

  @override
  Future<String> getLimitedUseToken() async => _appCheck.getLimitedUseToken();

  // The same stream FirebaseAppCheck's listeners use for the app. It lasts
  // until the last listener cancels.
  @override
  Stream<String?> get onTokenChange => _appCheck.onTokenChange;
}
