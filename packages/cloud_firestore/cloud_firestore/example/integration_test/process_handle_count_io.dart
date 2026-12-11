// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:ffi';

/// Returns the number of Win32 handles open in this process.
int processHandleCount() {
  final kernel32 = DynamicLibrary.open('kernel32.dll');
  final getCurrentProcess = kernel32
      .lookupFunction<IntPtr Function(), int Function()>('GetCurrentProcess');
  final getProcessHandleCount = kernel32
      .lookupFunction<
        Int32 Function(IntPtr, Pointer<Uint32>),
        int Function(int, Pointer<Uint32>)
      >('GetProcessHandleCount');
  final localAlloc = kernel32
      .lookupFunction<
        Pointer<Uint32> Function(Uint32, IntPtr),
        Pointer<Uint32> Function(int, int)
      >('LocalAlloc');
  final localFree = kernel32
      .lookupFunction<
        Pointer<Uint32> Function(Pointer<Uint32>),
        Pointer<Uint32> Function(Pointer<Uint32>)
      >('LocalFree');

  final count = localAlloc(0, sizeOf<Uint32>());
  if (count == nullptr) {
    throw StateError('LocalAlloc failed.');
  }
  try {
    if (getProcessHandleCount(getCurrentProcess(), count) == 0) {
      throw StateError('GetProcessHandleCount failed.');
    }
    return count.value;
  } finally {
    localFree(count);
  }
}
