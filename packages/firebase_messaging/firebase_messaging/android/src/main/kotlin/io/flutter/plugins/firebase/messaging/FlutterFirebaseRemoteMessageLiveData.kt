// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import androidx.lifecycle.LiveData
import com.google.firebase.messaging.RemoteMessage

@Deprecated("Use FlutterFirebaseRemoteMessageDispatcher")
public class FlutterFirebaseRemoteMessageLiveData : LiveData<RemoteMessage>() {
  public fun postRemoteMessage(remoteMessage: RemoteMessage) {
    FlutterFirebaseRemoteMessageDispatcher.getInstance().dispatch(remoteMessage)
  }

  public fun notifyObservers(remoteMessage: RemoteMessage) {
    setValue(remoteMessage)
  }

  public companion object {
    private var instance: FlutterFirebaseRemoteMessageLiveData? = null

    @JvmStatic
    public fun getInstance(): FlutterFirebaseRemoteMessageLiveData {
      if (instance == null) {
        instance = FlutterFirebaseRemoteMessageLiveData()
      }
      return instance!!
    }
  }
}
