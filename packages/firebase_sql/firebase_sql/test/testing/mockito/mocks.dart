// Copyright 2026 Google LLC
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import 'dart:math' show Random;

import 'package:firebase_app_check/firebase_app_check.dart'
    show FirebaseAppCheck;
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth, User;
import 'package:firebase_core/firebase_core.dart'
    show FirebaseApp, FirebaseOptions, FirebaseService;
import 'package:glados/glados.dart' as glados;
import 'package:mockito/annotations.dart' show GenerateMocks;
import 'package:mockito/mockito.dart' show when;

import '../glados/firebase_options_glados.dart' show FirebaseOptionsAny;
import 'mocks.mocks.dart' show MockFirebaseApp;

// Run the following command to generate the mocks:
//   cd packages/firebase_sql/firebase_sql &&
//   dart run build_runner build

@GenerateMocks([FirebaseApp, FirebaseAppCheck, FirebaseAuth, User])
void main() {}

class _TypedServiceMockFirebaseApp extends MockFirebaseApp {
  @override
  T? getService<T extends FirebaseService>() =>
      super.noSuchMethod(Invocation.genericMethod(#getService, [T], [T])) as T?;
}

MockFirebaseApp mockFirebaseApp({
  String? name,
  FirebaseOptions? options,
  glados.Generator<String>? nameGenerator,
  glados.Generator<FirebaseOptions>? optionsGenerator,
}) {
  final MockFirebaseApp mockFirebaseApp = _TypedServiceMockFirebaseApp();
  when(
    mockFirebaseApp.name,
  ).thenReturn(_resolve(name, nameGenerator, glados.any.letters));
  when(
    mockFirebaseApp.options,
  ).thenReturn(_resolve(options, optionsGenerator, glados.any.firebaseOptions));
  when(mockFirebaseApp.getService<FirebaseAuth>()).thenReturn(null);
  when(mockFirebaseApp.getService<FirebaseAppCheck>()).thenReturn(null);
  return mockFirebaseApp;
}

T _resolve<T>(
  T? value,
  glados.Generator<T>? generator1,
  glados.Generator<T> generator2,
) {
  if (value != null) {
    return value;
  }
  final generator = generator1 ?? generator2;
  return generator(Random(), 10).value;
}
