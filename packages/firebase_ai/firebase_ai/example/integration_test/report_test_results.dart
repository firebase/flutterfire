// Copyright 2026 Google LLC
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/common.dart' show Failure;
import 'package:integration_test/integration_test.dart';
import 'package:test_api/hooks.dart' show TestHandle;

bool _reportTestResultsRegistered = false;

/// Bridges plain `test()` verdicts into [IntegrationTestWidgetsFlutterBinding]
/// so `flutter drive` receives accurate pass/fail results on web.
///
/// [IntegrationTestWidgetsFlutterBinding] only records failures reported via
/// `flutter_test`'s `reportTestException` hook, which `testWidgets` triggers
/// and plain `test()` never does. Because `package:test_api` runs
/// `tearDownAll` callbacks in reverse registration (LIFO) order, registering
/// `tearDownAll` here after `ensureInitialized()` populates `binding.results`
/// right before the binding's own `tearDownAll` computes `allTestsPassed` from
/// `failureMethodsDetails`.
///
/// A second call (a suite importing two entrypoints that both call this)
/// would register another [setUp] and report each test twice.
void reportTestResultsToDriver(IntegrationTestWidgetsFlutterBinding binding) {
  if (_reportTestResultsRegistered) {
    return;
  }
  _reportTestResultsRegistered = true;
  final executed = <TestHandle>[];
  setUp(() => executed.add(TestHandle.current));
  tearDownAll(() {
    if (executed.isEmpty && binding.failureMethodsDetails.isEmpty) {
      binding.results['(suite)'] = Failure(
        '(suite)',
        'No tests were executed.',
      );
      return;
    }
    for (final test in executed) {
      if (test.shouldBeDone) {
        binding.results[test.name] ??= 'success';
        continue;
      }
      final alreadyRecorded = binding.results.entries.any(
        (e) =>
            e.value is Failure &&
            (test.name == e.key || test.name.endsWith(' ${e.key}')),
      );
      if (!alreadyRecorded) {
        binding.results[test.name] = Failure(
          test.name,
          'Test failed; see the browser console dump in the flutter drive log.',
        );
      }
    }
  });
}
