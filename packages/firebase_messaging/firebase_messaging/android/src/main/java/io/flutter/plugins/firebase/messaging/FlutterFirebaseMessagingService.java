// Copyright 2020 The Chromium Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.firebase.messaging;

import androidx.annotation.NonNull;
import com.google.firebase.messaging.FirebaseMessagingService;
import com.google.firebase.messaging.RemoteMessage;

public class FlutterFirebaseMessagingService extends FirebaseMessagingService {
  @Override
  public void onNewToken(@NonNull String token) {
    FlutterFirebaseMessagingPlugin.cacheToken(token);
    FlutterFirebaseTokenLiveData.getInstance().postToken(token);
  }

  @Override
  public void onRegistered(@NonNull String installationId) {
    FlutterFirebaseRegisteredLiveData.getInstance().postFid(installationId);
  }

  @Override
  public void onUnregistered(@NonNull String installationId) {
    FlutterFirebaseUnregisteredLiveData.getInstance().postFid(installationId);
  }

  @Override
  public void onMessageReceived(@NonNull RemoteMessage remoteMessage) {
    // Added for commenting purposes;
    // We don't handle the message here as we already handle it in the receiver and don't want to
    // duplicate.
  }
}
