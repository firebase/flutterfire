// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.
package io.flutter.plugins.firebase.storage

import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.junit.runners.JUnit4

@RunWith(JUnit4::class)
class FlutterFirebaseStorageAttachedEnginesTest {
  @Test
  fun reinitializeCleansEveryEngineThatIsStillAttached() {
    val engines = FlutterFirebaseStorageAttachedEngines<String>()
    val cleaned = mutableSetOf<String>()
    engines.add("main")
    engines.add("background")

    engines.reinitialize { cleaned.add(it) }

    assertEquals(setOf("main", "background"), cleaned)
  }

  @Test
  fun reinitializeSkipsAnEngineThatAlreadyDetached() {
    val engines = FlutterFirebaseStorageAttachedEngines<String>()
    val cleaned = mutableSetOf<String>()
    engines.add("main")
    engines.add("background")
    engines.remove("background")

    engines.reinitialize { cleaned.add(it) }

    assertEquals(setOf("main"), cleaned)
  }
}
