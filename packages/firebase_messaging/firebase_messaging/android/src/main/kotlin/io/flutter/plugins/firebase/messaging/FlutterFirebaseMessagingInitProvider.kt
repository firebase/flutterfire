// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.messaging

import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.content.pm.ProviderInfo
import android.database.Cursor
import android.net.Uri

public class FlutterFirebaseMessagingInitProvider : ContentProvider() {
  override fun attachInfo(context: Context, info: ProviderInfo) {
    super.attachInfo(context, info)
  }

  override fun onCreate(): Boolean {
    if (ContextHolder.getApplicationContext() == null) {
      var applicationContext = context
      if (applicationContext != null && applicationContext.applicationContext != null) {
        applicationContext = applicationContext.applicationContext
      }
      ContextHolder.setApplicationContext(applicationContext)
    }
    return false
  }

  override fun query(
      uri: Uri,
      projection: Array<out String>?,
      selection: String?,
      selectionArgs: Array<out String>?,
      sortOrder: String?,
  ): Cursor? = null

  override fun getType(uri: Uri): String? = null

  override fun insert(uri: Uri, values: ContentValues?): Uri? = null

  override fun delete(
      uri: Uri,
      selection: String?,
      selectionArgs: Array<out String>?,
  ): Int = 0

  override fun update(
      uri: Uri,
      values: ContentValues?,
      selection: String?,
      selectionArgs: Array<out String>?,
  ): Int = 0
}
