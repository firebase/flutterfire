// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import io.flutter.plugin.common.EventChannel
import java.util.ArrayDeque

internal const val EARLY_EVENT_CAPACITY = 64

internal class EarlyEventBuffer(
    private val capacity: Int = EARLY_EVENT_CAPACITY,
) {
  private val pending = ArrayDeque<Any>(capacity)
  private var sink: EventChannel.EventSink? = null

  fun onListen(events: EventChannel.EventSink) {
    sink = events
    while (pending.isNotEmpty()) {
      events.success(pending.removeFirst())
    }
  }

  fun onCancel() {
    sink = null
  }

  fun emit(event: Any) {
    val current = sink
    if (current != null) {
      current.success(event)
      return
    }
    if (pending.size >= capacity) {
      pending.removeFirst()
    }
    pending.addLast(event)
  }
}
