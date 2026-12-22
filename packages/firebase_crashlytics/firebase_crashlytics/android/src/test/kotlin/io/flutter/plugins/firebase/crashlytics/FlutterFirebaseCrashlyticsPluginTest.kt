// Copyright 2026 The Chromium Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.firebase.crashlytics

import android.content.ContextWrapper
import android.content.pm.ApplicationInfo
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugins.firebase.crashlytics.generated.RecordErrorRequest
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executor
import java.util.concurrent.TimeUnit
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class FlutterFirebaseCrashlyticsPluginTest {
  @get:Rule val folder = TemporaryFolder()

  /**
   * Records the threads that look up the application info, which every libapp.so read starts with,
   * and fails the first [failures] lookups like a process short of memory or file descriptors.
   */
  private class RecordingContext(nativeLibraryDir: File, private var failures: Int = 0) :
      ContextWrapper(null) {
    val applicationInfoThreads: MutableList<Thread> = CopyOnWriteArrayList()
    private val info = ApplicationInfo().apply { this.nativeLibraryDir = nativeLibraryDir.path }

    override fun getApplicationInfo(): ApplicationInfo {
      applicationInfoThreads.add(Thread.currentThread())
      if (failures > 0) {
        failures--
        throw IllegalStateException("Too many open files")
      }
      return info
    }

    fun withApk(apk: File): RecordingContext = apply { info.sourceDir = apk.path }
  }

  private object NoOpMessenger : BinaryMessenger {
    override fun send(channel: String, message: ByteBuffer?) {}

    override fun send(
        channel: String,
        message: ByteBuffer?,
        callback: BinaryMessenger.BinaryReply?
    ) {}

    override fun setMessageHandler(
        channel: String,
        handler: BinaryMessenger.BinaryMessageHandler?
    ) {}
  }

  private lateinit var nativeLibraryDir: File
  private lateinit var defaultBuildIdExecutor: Executor
  private lateinit var defaultFlutterBuildIdReporter: (String) -> Unit

  @Before
  fun setUp() {
    FlutterFirebaseCrashlyticsPlugin.buildIdOverride = null
    ElfBuildIdReader.clearCachedBuildId()
    nativeLibraryDir = folder.newFolder("lib")
    FileOutputStream(File(nativeLibraryDir, "libapp.so")).use {
      it.write(ElfBuildIdReaderTest.elfWithBuildId(0x42.toByte()))
    }
    // Runs the startup read on another thread, like the thread pool does, and waits for it so no
    // read outlives the test.
    defaultBuildIdExecutor = FlutterFirebaseCrashlyticsPlugin.buildIdExecutor
    defaultFlutterBuildIdReporter = FlutterFirebaseCrashlyticsPlugin.flutterBuildIdReporter
    FlutterFirebaseCrashlyticsPlugin.buildIdExecutor = Executor { runnable ->
      Thread(runnable).apply {
        start()
        join()
      }
    }
  }

  @After
  fun tearDown() {
    FlutterFirebaseCrashlyticsPlugin.buildIdOverride = null
    FlutterFirebaseCrashlyticsPlugin.buildIdExecutor = defaultBuildIdExecutor
    FlutterFirebaseCrashlyticsPlugin.flutterBuildIdReporter = defaultFlutterBuildIdReporter
    ElfBuildIdReader.clearCachedBuildId()
  }

  @Test
  fun onAttachedToEngine_readsLibappOnceInTheBackground() {
    // Every engine attaches its plugins on the main thread, which this test thread stands in for.
    var reads = 0
    repeat(2) {
      val context = RecordingContext(nativeLibraryDir)

      FlutterFirebaseCrashlyticsPlugin().attachToEngine(context, NoOpMessenger)

      assertFalse(context.applicationInfoThreads.contains(Thread.currentThread()))
      reads += context.applicationInfoThreads.size
    }
    // Read at the first attach, so a first error report doesn't have to.
    assertEquals(1, reads)
    assertEquals(
        ElfBuildIdReaderTest.hexWithFirstByte(0x42.toByte()),
        ElfBuildIdReader.cachedBuildId(RecordingContext(nativeLibraryDir)))
  }

  @Test
  fun cachedBuildId_readsLibappOncePerProcess() {
    val firstEngine = RecordingContext(nativeLibraryDir)
    val secondEngine = RecordingContext(nativeLibraryDir)

    val expected = ElfBuildIdReaderTest.hexWithFirstByte(0x42.toByte())
    assertEquals(expected, ElfBuildIdReader.cachedBuildId(firstEngine))
    assertEquals(expected, ElfBuildIdReader.cachedBuildId(firstEngine))
    assertEquals(expected, ElfBuildIdReader.cachedBuildId(secondEngine))

    assertEquals(
        1, firstEngine.applicationInfoThreads.size + secondEngine.applicationInfoThreads.size)
  }

  @Test
  fun cachedBuildId_readsAgainAfterAFailedRead() {
    val context = RecordingContext(nativeLibraryDir, failures = 1)

    assertNull(ElfBuildIdReader.cachedBuildId(context))
    assertEquals(
        ElfBuildIdReaderTest.hexWithFirstByte(0x42.toByte()),
        ElfBuildIdReader.cachedBuildId(context))
  }

  @Test
  fun cachedBuildId_keepsALibraryWithoutBuildId() {
    // Debug (JIT) builds have no libapp.so: that answer does not change, so it is kept.
    val apk = folder.newFile("base.apk")
    ZipOutputStream(FileOutputStream(apk)).use {
      it.putNextEntry(ZipEntry("AndroidManifest.xml"))
      it.closeEntry()
    }
    val context = RecordingContext(folder.newFolder("empty")).withApk(apk)

    assertNull(ElfBuildIdReader.cachedBuildId(context))
    val lookups = context.applicationInfoThreads.size
    assertNull(ElfBuildIdReader.cachedBuildId(context))

    assertEquals(lookups, context.applicationInfoThreads.size)
  }

  @Test
  fun setBuildIdOverride_persistsAcrossPluginInstancesAndClearsWithNullOrEmpty() {
    val firstEnginePlugin = FlutterFirebaseCrashlyticsPlugin()
    val secondEnginePlugin = FlutterFirebaseCrashlyticsPlugin()
    val context = RecordingContext(nativeLibraryDir)

    firstEnginePlugin.setBuildIdOverride("patch-build-id") { result ->
      assertTrue(result.isSuccess)
    }
    assertEquals("patch-build-id", FlutterFirebaseCrashlyticsPlugin.buildIdOverride)
    assertEquals(
        "patch-build-id",
        FlutterFirebaseCrashlyticsPlugin.effectiveBuildId(
            FlutterFirebaseCrashlyticsPlugin.buildIdOverride, "dart-snapshot-id") {
              ElfBuildIdReader.cachedBuildId(context)
            })

    secondEnginePlugin.setBuildIdOverride("") { result -> assertTrue(result.isSuccess) }
    assertNull(FlutterFirebaseCrashlyticsPlugin.buildIdOverride)
    assertEquals(
        ElfBuildIdReaderTest.hexWithFirstByte(0x42.toByte()),
        FlutterFirebaseCrashlyticsPlugin.effectiveBuildId(
            FlutterFirebaseCrashlyticsPlugin.buildIdOverride, "dart-snapshot-id") {
              ElfBuildIdReader.cachedBuildId(context)
            })

    firstEnginePlugin.setBuildIdOverride("patch-build-id") { result ->
      assertTrue(result.isSuccess)
    }
    secondEnginePlugin.setBuildIdOverride(null) { result -> assertTrue(result.isSuccess) }
    assertNull(FlutterFirebaseCrashlyticsPlugin.buildIdOverride)
  }

  /** Calls [FlutterFirebaseCrashlyticsPlugin.recordError] and waits for it to finish. */
  private fun recordErrorAndWait(plugin: FlutterFirebaseCrashlyticsPlugin) {
    val done = CountDownLatch(1)
    plugin.recordError(
        RecordErrorRequest(
            exception = "exception",
            information = "",
            fatal = false,
            buildId = "dart-snapshot-id",
            loadingUnits = emptyList(),
            stackTraceElements = emptyList())) {
          // Reporting the error itself fails without a FirebaseApp, which happens after the build
          // ID is reported.
          done.countDown()
        }
    assertTrue(done.await(10, TimeUnit.SECONDS))
  }

  @Test
  fun recordError_reportsTheOverrideWithoutReadingLibappAndTheElfBuildIdOnceCleared() {
    val reported: MutableList<String> = CopyOnWriteArrayList()
    FlutterFirebaseCrashlyticsPlugin.flutterBuildIdReporter = { reported.add(it) }
    // Skip the startup read so that only recordError could read libapp.so.
    FlutterFirebaseCrashlyticsPlugin.buildIdExecutor = Executor {}
    val context = RecordingContext(nativeLibraryDir)
    val plugin = FlutterFirebaseCrashlyticsPlugin()
    plugin.attachToEngine(context, NoOpMessenger)

    plugin.setBuildIdOverride("patch-build-id") {}
    recordErrorAndWait(plugin)

    assertEquals(listOf("patch-build-id"), reported)
    assertTrue(context.applicationInfoThreads.isEmpty())

    val elfBuildId = ElfBuildIdReaderTest.hexWithFirstByte(0x42.toByte())
    for (cleared in listOf(null, "")) {
      plugin.setBuildIdOverride("patch-build-id") {}
      plugin.setBuildIdOverride(cleared) {}
      reported.clear()

      recordErrorAndWait(plugin)

      assertEquals("cleared with ${cleared?.let { "\"\"" }}", listOf(elfBuildId), reported)
    }
    assertEquals(1, context.applicationInfoThreads.size)
  }

  @Test
  fun effectiveBuildId_prefersTheOverrideWithoutReadingLibapp() {
    var elfReads = 0
    val buildId =
        FlutterFirebaseCrashlyticsPlugin.effectiveBuildId("patch", "dart") {
          elfReads++
          "elf"
        }

    assertEquals("patch", buildId)
    assertEquals(0, elfReads)
  }

  @Test
  fun effectiveBuildId_prefersTheElfBuildIdWithoutAnOverride() {
    assertEquals("elf", FlutterFirebaseCrashlyticsPlugin.effectiveBuildId(null, "dart") { "elf" })
  }

  @Test
  fun effectiveBuildId_treatsEmptyOverrideAsUnset() {
    assertEquals("elf", FlutterFirebaseCrashlyticsPlugin.effectiveBuildId("", "dart") { "elf" })
  }

  @Test
  fun effectiveBuildId_fallsBackToTheDartBuildId() {
    assertEquals("dart", FlutterFirebaseCrashlyticsPlugin.effectiveBuildId(null, "dart") { null })
  }
}
