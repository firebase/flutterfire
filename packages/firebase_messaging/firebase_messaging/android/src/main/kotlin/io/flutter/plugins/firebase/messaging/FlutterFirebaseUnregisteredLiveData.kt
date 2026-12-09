// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import androidx.lifecycle.LiveData

public class FlutterFirebaseUnregisteredLiveData : LiveData<String>() {
  public fun postFid(fid: String) {
    postValue(fid)
  }

  public companion object {
    private var instance: FlutterFirebaseUnregisteredLiveData? = null

    @JvmStatic
    public fun getInstance(): FlutterFirebaseUnregisteredLiveData {
      if (instance == null) {
        instance = FlutterFirebaseUnregisteredLiveData()
      }
      return instance!!
    }
  }
}
