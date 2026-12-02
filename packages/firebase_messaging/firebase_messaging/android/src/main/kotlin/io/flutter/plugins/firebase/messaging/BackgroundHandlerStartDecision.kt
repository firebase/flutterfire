// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

class BackgroundHandlerStartDecision private constructor() {
  public enum class Action {
    START,
    SKIP,
    SKIP_AND_CLEAR,
  }

  public companion object {
    @JvmStatic
    public fun decide(callbackHandle: Long, manifestEnabled: Boolean?): Action {
      if (manifestEnabled == false) {
        return Action.SKIP_AND_CLEAR
      }
      if (callbackHandle == 0L) {
        return Action.SKIP
      }
      return Action.START
    }

    @JvmStatic
    public fun manifestValue(raw: Any?): Boolean? {
      if (raw is Boolean) {
        return raw
      }
      if (raw is String) {
        if ("true".equals(raw, ignoreCase = true)) {
          return true
        }
        if ("false".equals(raw, ignoreCase = true)) {
          return false
        }
      }
      return null
    }
  }
}
