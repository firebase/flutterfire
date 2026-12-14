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

/// Mimics PostgREST returning an empty array when no rows match, which
/// `maybeSingle()` handles client-side by returning `null`.
class ZeroRowsHttpClient extends BaseClient {
  BaseRequest? lastRequest;

  @override
  Future<StreamedResponse> send(BaseRequest request) async {
    lastRequest = request;
    await request.finalize().drain<void>();
    return StreamedResponse(
      Stream.value(utf8.encode('[]')),
      200,
      headers: const {
        'content-type': 'application/json',
        'content-range': '*/0',
      },
      request: request,
    );
  }
}

void main() {
  test(
    'maybeSingle().count() returns null data and count 0 when no rows match',
    () async {
      final zeroRowsHttpClient = ZeroRowsHttpClient();
      final firebaseSql = createLocalFirebaseSql(
        settings: FirebaseSqlSettings(
          httpClientFactory: () => zeroRowsHttpClient,
        ),
      );

      final response = await firebaseSql
          .from('users')
          .update(const {'name': 'x'})
          .select()
          .maybeSingle()
          .count();

      expect(response.data, isNull);
      expect(response.count, 0);
      expect(
        zeroRowsHttpClient.lastRequest?.headers['Accept'],
        isNot('application/vnd.pgrst.object+json'),
      );

      await firebaseSql.terminate();
    },
  );
}
