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

// ignore_for_file: avoid_redundant_argument_values

@Tags(['postgrest'])
library;

import 'package:firebase_sql/firebase_sql.dart';
import 'package:flutter_test/flutter_test.dart';

import 'custom_http_client.dart';
import 'test_utils.dart';

void main() {
  late CustomHttpClient customHttpClient;
  late FirebaseSql firebaseSql;

  setUp(() {
    customHttpClient = CustomHttpClient();
    firebaseSql = createLocalFirebaseSql(
      settings: FirebaseSqlSettings(httpClientFactory: () => customHttpClient),
    );
  });

  tearDown(() async {
    await firebaseSql.terminate();
  });

  test('explain defaults to a text plan', () async {
    try {
      await firebaseSql.from('users').select().explain();
    } catch (_) {}

    expect(
      customHttpClient.lastRequest!.headers['Accept'],
      startsWith('application/vnd.pgrst.plan+text;'),
    );
  });

  test('explain requests a json plan', () async {
    try {
      await firebaseSql
          .from('users')
          .select()
          .explain(format: ExplainFormat.json);
    } catch (_) {}

    expect(
      customHttpClient.lastRequest!.headers['Accept'],
      startsWith('application/vnd.pgrst.plan+json;'),
    );
  });

  test('explain forwards options alongside the format', () async {
    try {
      await firebaseSql
          .from('users')
          .select()
          .explain(analyze: true, verbose: true, format: ExplainFormat.json);
    } catch (_) {}

    final accept = customHttpClient.lastRequest!.headers['Accept']!;
    expect(
      accept,
      startsWith('application/vnd.pgrst.plan+json;'),
      reason: 'format should drive the media type suffix',
    );
    expect(accept, contains('options=analyze|verbose'));
  });
}
