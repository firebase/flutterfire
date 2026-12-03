// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

// Only applicable to v1 embedding applications.
internal class PluginRegistrantException :
    RuntimeException(
        "PluginRegistrantCallback is not set. Did you forget to call" +
            " FlutterFirebaseMessagingBackgroundService.setPluginRegistrant? See the" +
            " documentation for instructions.",
    )
