// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import androidx.annotation.RequiresApi
import androidx.core.app.ActivityCompat
import io.flutter.plugin.common.PluginRegistry

internal class FlutterFirebasePermissionManager : PluginRegistry.RequestPermissionsResultListener {
  public fun interface RequestPermissionsSuccessCallback {
    public fun onSuccess(results: Int)
  }

  private val requestLock = Any()
  private val permissionCode = 240
  private var successCallback: RequestPermissionsSuccessCallback? = null
  private var requestInProgress = false

  override fun onRequestPermissionsResult(
      requestCode: Int,
      permissions: Array<out String>,
      grantResults: IntArray,
  ): Boolean {
    val callback: RequestPermissionsSuccessCallback
    synchronized(requestLock) {
      if (!requestInProgress || requestCode != permissionCode || successCallback == null) {
        return false
      }

      callback = successCallback!!
      successCallback = null
      requestInProgress = false
    }

    val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
    callback.onSuccess(if (granted) 1 else 0)
    return true
  }

  private fun setRequestInProgress(
      successCallback: RequestPermissionsSuccessCallback,
  ): Boolean {
    synchronized(requestLock) {
      if (requestInProgress) {
        return false
      }

      requestInProgress = true
      this.successCallback = successCallback
      return true
    }
  }

  @RequiresApi(api = 33)
  public fun requestPermissions(
      activity: Activity?,
      successCallback: RequestPermissionsSuccessCallback,
      errorCallback: ErrorCallback,
  ) {
    if (activity == null) {
      errorCallback.onError("Unable to detect current Android Activity.")
      return
    }

    if (!setRequestInProgress(successCallback)) {
      errorCallback.onError(REQUEST_IN_PROGRESS_ERROR)
      return
    }

    val permissions = ArrayList<String>()
    permissions.add(Manifest.permission.POST_NOTIFICATIONS)
    ActivityCompat.requestPermissions(activity, permissions.toTypedArray(), permissionCode)
  }

  private companion object {
    const val REQUEST_IN_PROGRESS_ERROR =
        "A request for permissions is already running, please wait for it to finish before doing " +
            "another request."
  }
}
