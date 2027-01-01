// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

package io.flutter.plugins.firebase.core;

import static org.junit.Assert.assertSame;
import static org.junit.Assert.fail;

import com.google.android.gms.tasks.Task;
import com.google.android.gms.tasks.Tasks;
import com.google.firebase.FirebaseApp;
import java.lang.ref.ReferenceQueue;
import java.lang.ref.WeakReference;
import java.lang.reflect.Field;
import java.util.Collections;
import java.util.Map;
import org.junit.Test;

public class FlutterFirebasePluginRegistryTest {
  private static final String CHANNEL_NAME = "plugins.flutter.io/test_plugin";

  @Test
  public void registerPlugin_keepsPluginAfterGarbageCollection() throws Exception {
    // Inspect the registry directly so this test needs neither a FirebaseApp nor an Android looper.
    Field field = FlutterFirebasePluginRegistry.class.getDeclaredField("registeredPlugins");
    field.setAccessible(true);
    Map<?, ?> plugins = (Map<?, ?>) field.get(null);

    TestPlugin plugin = new TestPlugin();
    // The plugin does not keep a reference to the non-interned channel name.
    FlutterFirebasePluginRegistry.registerPlugin(new String(CHANNEL_NAME), plugin);
    try {
      awaitGarbageCollection();
      synchronized (plugins) {
        assertSame(plugin, plugins.get(CHANNEL_NAME));
      }
    } finally {
      synchronized (plugins) {
        plugins.remove(CHANNEL_NAME);
      }
    }
  }

  private static void awaitGarbageCollection() throws InterruptedException {
    ReferenceQueue<Object> queue = new ReferenceQueue<>();
    WeakReference<Object> control = new WeakReference<>(new Object(), queue);
    for (int i = 0; i < 50; i++) {
      System.gc();
      if (queue.remove(100) == control) {
        return;
      }
    }
    fail("The garbage collector did not collect the control object");
  }

  private static class TestPlugin implements FlutterFirebasePlugin {
    @Override
    public Task<Map<String, Object>> getPluginConstantsForFirebaseApp(FirebaseApp firebaseApp) {
      return Tasks.forResult(Collections.emptyMap());
    }

    @Override
    public Task<Void> didReinitializeFirebaseCore() {
      return Tasks.forResult(null);
    }
  }
}
