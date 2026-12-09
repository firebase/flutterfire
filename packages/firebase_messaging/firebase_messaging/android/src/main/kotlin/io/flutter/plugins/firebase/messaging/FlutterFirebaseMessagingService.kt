// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

public class FlutterFirebaseMessagingService : FirebaseMessagingService() {
  override fun onNewToken(token: String) {
    FlutterFirebaseTokenLiveData.getInstance().postToken(token)
  }

  override fun onRegistered(installationId: String) {
    FlutterFirebaseRegisteredLiveData.getInstance().postFid(installationId)
  }

  override fun onUnregistered(installationId: String) {
    FlutterFirebaseUnregisteredLiveData.getInstance().postFid(installationId)
  }

  override fun onMessageReceived(remoteMessage: RemoteMessage) {}
}
