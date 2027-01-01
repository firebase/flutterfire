// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.firestore;

import static org.junit.Assert.assertEquals;

import com.google.firebase.firestore.FirebaseFirestoreSettings;
import com.google.firebase.firestore.PersistentCacheSettings;
import org.junit.Test;

public class FirestoreCacheSettingsTest {
  @Test
  public void unlimitedCacheSizeIsPassedToTheSdk() {
    // `Settings.CACHE_SIZE_UNLIMITED` in Dart.
    assertEquals(FirebaseFirestoreSettings.CACHE_SIZE_UNLIMITED, nativeCacheSize(-1L));
  }

  @Test
  public void missingCacheSizeUsesTheDefault() {
    assertEquals(104857600L, nativeCacheSize(null));
  }

  @Test
  public void givenCacheSizeIsPassedToTheSdk() {
    assertEquals(10000000L, nativeCacheSize(10000000L));
  }

  private static long nativeCacheSize(Long cacheSizeBytes) {
    GeneratedAndroidFirebaseFirestore.InternalFirebaseSettings settings =
        new GeneratedAndroidFirebaseFirestore.InternalFirebaseSettings.Builder()
            .setPersistenceEnabled(true)
            .setCacheSizeBytes(cacheSizeBytes)
            .setIgnoreUndefinedProperties(false)
            .build();
    GeneratedAndroidFirebaseFirestore.FirestorePigeonFirebaseApp app =
        new GeneratedAndroidFirebaseFirestore.FirestorePigeonFirebaseApp.Builder()
            .setAppName("app")
            .setSettings(settings)
            .setDatabaseURL("(default)")
            .build();
    FirebaseFirestoreSettings nativeSettings =
        FlutterFirebaseFirestorePlugin.getSettingsFromPigeon(app);
    return ((PersistentCacheSettings) nativeSettings.getCacheSettings()).getSizeBytes();
  }
}
