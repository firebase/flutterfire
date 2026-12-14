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

import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_sql/firebase_sql.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';

import 'test_utils.dart';

_ResponseFactory _errorStatus(int code) =>
    (request) => Future.value(
      StreamedResponse(
        Stream.value(
          Uint8List.fromList('{"message":"err","code":"$code"}'.codeUnits),
        ),
        code,
        request: request,
        headers: const {'content-type': 'application/json'},
      ),
    );

typedef _ResponseFactory = Future<StreamedResponse> Function(BaseRequest);

class _MockClient extends BaseClient {
  final _ResponseFactory _response;
  _MockClient(this._response);

  @override
  Future<StreamedResponse> send(BaseRequest request) => _response(request);
}

FirebaseSql _buildClient(_MockClient mock) {
  final client = createLocalFirebaseSql(
    settings: FirebaseSqlSettings(httpClientFactory: () => mock),
  );
  addTearDown(client.terminate);
  return client;
}

void main() {
  group('stack trace', () {
    test('includes caller frame when FirebaseSqlException is thrown', () async {
      final client = _buildClient(_MockClient(_errorStatus(400)));

      StackTrace? capturedTrace;

      Future<void> theCallerFunction() async {
        try {
          await client.from('users').select();
        } catch (_, trace) {
          capturedTrace = trace;
          rethrow;
        }
      }

      await expectLater(
        theCallerFunction(),
        throwsA(
          isA<FirebaseSqlException>().having(
            (e) => e.category,
            'category',
            FirebaseSqlExceptionCategory.sqlPostgrest,
          ),
        ),
      );

      expect(
        capturedTrace?.toString(),
        contains('theCallerFunction'),
        reason: 'Stack trace should include the caller frame',
      );
    });

    test('includes caller frame when using .then() with onError', () async {
      final client = _buildClient(_MockClient(_errorStatus(400)));

      StackTrace? capturedTrace;

      Future<void> anotherCallerFunction() async {
        await client
            .from('users')
            .select()
            .then(
              (_) {},
              onError: (Object error, StackTrace trace) {
                capturedTrace = trace;
                throw error;
              },
            );
      }

      await expectLater(
        anotherCallerFunction(),
        throwsA(isA<FirebaseSqlException>()),
      );

      expect(
        capturedTrace?.toString(),
        contains('anotherCallerFunction'),
        reason: 'Stack trace passed to onError should include the caller frame',
      );
    });

    test(
      'includes caller frame when using single-arg onError that re-throws',
      () async {
        final client = _buildClient(_MockClient(_errorStatus(400)));

        StackTrace? capturedTrace;

        Future<void> singleArgCallerFunction() async {
          try {
            await client
                .from('users')
                .select()
                .then((_) {}, onError: (Object error) => throw error);
          } catch (_, trace) {
            capturedTrace = trace;
            rethrow;
          }
        }

        await expectLater(
          singleArgCallerFunction(),
          throwsA(isA<FirebaseSqlException>()),
        );

        expect(
          capturedTrace?.toString(),
          contains('singleArgCallerFunction'),
          reason:
              'Outer catch should include the caller frame even with a single-arg onError',
        );
      },
    );

    test('includes caller frame for non-FirebaseSqlException errors', () async {
      final client = _buildClient(
        _MockClient((_) async => throw const SocketException('refused')),
      );

      StackTrace? capturedTrace;

      Future<void> networkErrorFunction() async {
        try {
          await client.from('users').select().retry(enabled: false);
        } catch (_, trace) {
          capturedTrace = trace;
          rethrow;
        }
      }

      await expectLater(
        networkErrorFunction(),
        throwsA(isA<SocketException>()),
      );

      expect(
        capturedTrace?.toString(),
        contains('networkErrorFunction'),
        reason:
            'Stack trace should include the caller frame for network errors',
      );
    });

    test(
      'includes caller frame when error passes through whenComplete',
      () async {
        final client = _buildClient(_MockClient(_errorStatus(400)));

        StackTrace? capturedTrace;
        var actionCalled = false;

        Future<void> whenCompleteFunction() async {
          try {
            await client
                .from('users')
                .select()
                .whenComplete(() => actionCalled = true);
          } catch (_, trace) {
            capturedTrace = trace;
            rethrow;
          }
        }

        await expectLater(
          whenCompleteFunction(),
          throwsA(isA<FirebaseSqlException>()),
        );

        expect(actionCalled, isTrue);
        expect(
          capturedTrace?.toString(),
          contains('whenCompleteFunction'),
          reason:
              'Stack trace should include the caller frame after whenComplete',
        );
      },
    );
  });
}
