// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.
package io.flutter.plugins.firebase.storage

import java.util.concurrent.ConcurrentHashMap

internal class FlutterFirebaseStorageAttachedEngines<T : Any> {
  private val engines = ConcurrentHashMap.newKeySet<T>()

  fun add(engine: T) {
    engines.add(engine)
  }

  fun remove(engine: T) {
    engines.remove(engine)
  }

  fun reinitialize(action: (T) -> Unit) {
    ArrayList(engines).forEach(action)
  }
}
