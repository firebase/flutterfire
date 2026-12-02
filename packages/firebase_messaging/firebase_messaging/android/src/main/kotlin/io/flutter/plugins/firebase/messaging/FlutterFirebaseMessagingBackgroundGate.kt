// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import android.content.Context
import android.content.pm.PackageManager
import android.util.Log
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executor
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

class FlutterFirebaseMessagingBackgroundGate private constructor() {
  public companion object {
    public const val METADATA_KEY: String = "firebase_messaging_background_handler_enabled"

    private const val TAG = "FLTFireBGExecutor"
    private val manifestLock = Any()
    private val clearExecutor: Executor = Executors.newSingleThreadExecutor()

    private var manifestRead = false
    private var manifestEnabled: Boolean? = null

    @JvmStatic
    public fun decide(context: Context?): BackgroundHandlerStartDecision.Action {
      val appContext = applicationContext(context)
      return BackgroundHandlerStartDecision.decide(
          FlutterFirebaseMessagingBackgroundExecutor.readPluginCallbackHandle(appContext),
          manifestEnabled(appContext),
      )
    }

    @JvmStatic
    public fun handlerDisabled(context: Context?): Boolean =
        manifestEnabled(applicationContext(context)) == false

    @JvmStatic
    public fun clearHandles(context: Context?) {
      FlutterFirebaseMessagingBackgroundExecutor.clearCallbackHandles(
          applicationContext(context),
      )
    }

    // Preference writes must not run on the main thread. Service startup calls this instead.
    @JvmStatic
    public fun clearHandlesAsync(context: Context?) {
      val appContext = applicationContext(context)
      clearExecutor.execute { clearHandles(appContext) }
    }

    @JvmStatic
    @Throws(InterruptedException::class)
    public fun awaitClearForTests() {
      val latch = CountDownLatch(1)
      clearExecutor.execute(latch::countDown)
      if (!latch.await(5, TimeUnit.SECONDS)) {
        throw AssertionError("callback handle clear did not finish")
      }
    }

    @JvmStatic
    public fun resetForTests() {
      synchronized(manifestLock) {
        manifestRead = false
        manifestEnabled = null
      }
    }

    private fun manifestEnabled(context: Context?): Boolean? {
      synchronized(manifestLock) {
        if (manifestRead) {
          return manifestEnabled
        }
      }
      if (context == null) {
        return null
      }
      val value = loadManifestEnabled(context)
      synchronized(manifestLock) {
        if (!manifestRead) {
          manifestEnabled = value
          manifestRead = true
        }
        return manifestEnabled
      }
    }

    private fun loadManifestEnabled(context: Context): Boolean? {
      try {
        val info =
            context.packageManager.getApplicationInfo(
                context.packageName,
                PackageManager.GET_META_DATA,
            )
        val metadata = info.metaData
        if (metadata == null || !metadata.containsKey(METADATA_KEY)) {
          return null
        }
        return BackgroundHandlerStartDecision.manifestValue(metadata.get(METADATA_KEY))
      } catch (exception: PackageManager.NameNotFoundException) {
        Log.w(TAG, "Could not read $METADATA_KEY from the manifest.", exception)
        return null
      }
    }

    private fun applicationContext(context: Context?): Context? {
      if (context == null) {
        return null
      }
      return context.applicationContext ?: context
    }
  }
}
