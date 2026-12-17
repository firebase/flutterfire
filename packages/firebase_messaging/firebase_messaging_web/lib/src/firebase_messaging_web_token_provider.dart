// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show MessagingTokenProvider;
import 'package:firebase_messaging_web/firebase_messaging_web.dart';

/// The [MessagingTokenProvider] for web.
///
/// Registered by `FirebaseMessagingWeb.registerWith`.
class FirebaseMessagingWebTokenProvider implements MessagingTokenProvider {
  /// Creates the provider for [app].
  FirebaseMessagingWebTokenProvider(this.app);

  /// The app whose Messaging instance supplies the token.
  final FirebaseApp app;

  @override
  Future<String?> getFcmToken() async {
    // Messaging serves the default app only.
    if (app.name != defaultFirebaseAppName) {
      return null;
    }
    try {
      return await FirebaseMessagingWeb(app: app).getCachedToken();
    } catch (_) {
      // A failed read is reported as no token.
      return null;
    }
  }
}
