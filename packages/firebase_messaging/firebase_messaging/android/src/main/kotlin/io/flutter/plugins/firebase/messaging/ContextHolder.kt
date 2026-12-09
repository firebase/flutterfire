// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import android.content.Context
import android.util.Log

public class ContextHolder {
  public companion object {
    private var applicationContext: Context? = null

    @JvmStatic public fun getApplicationContext(): Context? = applicationContext

    @JvmStatic
    public fun setApplicationContext(applicationContext: Context?) {
      Log.d("FLTFireContextHolder", "received application context.")
      this.applicationContext = applicationContext
    }
  }
}
