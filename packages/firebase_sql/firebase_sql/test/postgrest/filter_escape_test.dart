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

import 'dart:convert';

import 'package:firebase_sql/firebase_sql.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';

import 'test_utils.dart';

/// Captures the URL of the request the builder generates and returns an empty
/// result set, so we can assert on the query string without a live server.
class _CapturingClient extends BaseClient {
  Uri? lastUrl;

  @override
  Future<StreamedResponse> send(BaseRequest request) async {
    lastUrl = request.url;
    return StreamedResponse(
      Stream.value(utf8.encode('[]')),
      200,
      request: request,
      headers: const {'content-type': 'application/json'},
    );
  }
}

void main() {
  test('escapes double quotes and backslashes in list filter values', () async {
    final mockHttpClient = _CapturingClient();
    final firebaseSql = createLocalFirebaseSql(
      settings: FirebaseSqlSettings(httpClientFactory: () => mockHttpClient),
    );

    await firebaseSql.from('t').select().inFilter('name', const [r'a"b\c']);

    // The `"` and `\` are backslash-escaped so the element stays a single,
    // well-formed quoted value rather than `in.("a"b\c")`.
    expect(mockHttpClient.lastUrl!.queryParameters['name'], r'in.("a\"b\\c")');

    await firebaseSql.terminate();
  });
}
