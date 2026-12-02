// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import io.flutter.plugin.common.EventChannel
import org.junit.Assert.assertEquals
import org.junit.Test

class EarlyEventBufferTest {
  @Test
  fun replaysEventsEmittedBeforeListenInOrder() {
    val buffer = EarlyEventBuffer()
    buffer.emit("a")
    buffer.emit("b")

    val sink = RecordingSink()
    buffer.onListen(sink)

    assertEquals(listOf<Any?>("a", "b"), sink.events)
  }

  @Test
  fun dropsTheOldestEventPastCapacity() {
    val buffer = EarlyEventBuffer()
    for (i in 0 until EARLY_EVENT_CAPACITY + 1) {
      buffer.emit(i)
    }

    val sink = RecordingSink()
    buffer.onListen(sink)

    assertEquals(EARLY_EVENT_CAPACITY, sink.events.size)
    assertEquals(1, sink.events.first())
    assertEquals(EARLY_EVENT_CAPACITY, sink.events.last())
  }

  @Test
  fun deliversEventsAfterListenDirectly() {
    val buffer = EarlyEventBuffer()
    val sink = RecordingSink()
    buffer.onListen(sink)

    buffer.emit("live")

    assertEquals(listOf<Any?>("live"), sink.events)
  }

  @Test
  fun keepsEventsThatArriveAfterCancel() {
    val buffer = EarlyEventBuffer()
    buffer.onListen(RecordingSink())
    buffer.onCancel()
    buffer.emit("while-cancelled")

    val sink = RecordingSink()
    buffer.onListen(sink)

    assertEquals(listOf<Any?>("while-cancelled"), sink.events)
  }

  private class RecordingSink : EventChannel.EventSink {
    val events = ArrayList<Any?>()

    override fun success(event: Any?) {
      events.add(event)
    }

    override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {}

    override fun endOfStream() {}
  }
}
