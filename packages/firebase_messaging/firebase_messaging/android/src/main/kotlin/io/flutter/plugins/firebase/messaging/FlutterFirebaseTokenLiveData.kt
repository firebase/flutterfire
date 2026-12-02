// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import androidx.lifecycle.LiveData

public class FlutterFirebaseTokenLiveData : LiveData<String>() {
  public fun postToken(token: String) {
    postValue(token)
  }

  public companion object {
    private var instance: FlutterFirebaseTokenLiveData? = null

    @JvmStatic
    public fun getInstance(): FlutterFirebaseTokenLiveData {
      if (instance == null) {
        instance = FlutterFirebaseTokenLiveData()
      }
      return instance!!
    }
  }
}
