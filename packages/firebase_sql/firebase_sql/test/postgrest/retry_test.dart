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

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_sql/firebase_sql.dart';
import 'package:firebase_sql/src/core/zone_overrides.dart'
    show runWithRetryDelay;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';

import 'test_utils.dart';

typedef _ResponseFactory = Future<StreamedResponse> Function(BaseRequest);

_ResponseFactory _ok() =>
    (request) => Future.value(
      StreamedResponse(
        Stream.value(Uint8List.fromList('[]'.codeUnits)),
        200,
        request: request,
        headers: const {'content-type': 'application/json'},
      ),
    );

_ResponseFactory _status(int code) =>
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

_ResponseFactory _networkError() =>
    (_) => Future.error(
      const SocketException('Connection refused'),
      StackTrace.current,
    );

class _MockRetryClient extends BaseClient {
  final List<_ResponseFactory> _responses;
  final Duration Function(int index) _responseLatency;
  final List<BaseRequest> requests = [];

  _MockRetryClient(
    this._responses, {
    Duration Function(int index)? responseLatency,
  }) : _responseLatency =
           responseLatency ?? ((_) => const Duration(milliseconds: 200));

  int get callCount => requests.length;

  @override
  Future<StreamedResponse> send(BaseRequest request) async {
    final index = requests.length;
    requests.add(request);
    if (index >= _responses.length) {
      throw StateError(
        'Unexpected call #${index + 1}, only ${_responses.length} configured',
      );
    }

    final completer = Completer<StreamedResponse>();
    if (request is AbortableRequest) {
      unawaited(
        request.abortTrigger?.then((_) {
          if (!completer.isCompleted) {
            completer.completeError(
              RequestAbortedException(),
              StackTrace.current,
            );
          }
        }),
      );
    }
    unawaited(
      Future.delayed(_responseLatency(index)).then((_) {
        if (!completer.isCompleted) {
          completer.complete(_responses[index](request));
        }
      }),
    );
    return completer.future;
  }
}

Duration zeroRetryDelay(_) => Duration.zero;

FirebaseSql _buildClient(_MockRetryClient mock) {
  final client = runWithRetryDelay(
    zeroRetryDelay,
    () => createLocalFirebaseSql(
      settings: FirebaseSqlSettings(httpClientFactory: () => mock),
    ),
  );
  addTearDown(client.terminate);
  return client;
}

void main() {
  group('retry logic', () {
    test(
      'GET retries on 520 then succeeds, X-Retry-Count increments',
      () async {
        final mock = _MockRetryClient([_status(520), _status(520), _ok()]);
        final client = _buildClient(mock);

        final result = await client.from('users').select();

        expect(result, isEmpty);
        expect(mock.callCount, 3);
        // Initial attempt: no header
        expect(mock.requests[0].headers['x-retry-count'], isNull);
        // First retry: X-Retry-Count: 1
        expect(mock.requests[1].headers['x-retry-count'], '1');
        // Second retry: X-Retry-Count: 2
        expect(mock.requests[2].headers['x-retry-count'], '2');
      },
    );

    test('HEAD retries on 520 then succeeds', () async {
      final mock = _MockRetryClient([
        _status(520),
        (request) => Future.value(
          StreamedResponse(
            const Stream.empty(),
            200,
            request: request,
            headers: const {'content-range': '*/4'},
          ),
        ),
      ]);
      final client = _buildClient(mock);

      final count = await client.from('users').count();

      expect(count, 4);
      expect(mock.callCount, 2);
      expect(mock.requests[1].headers['x-retry-count'], '1');
    });

    test('POST does not retry on 520', () async {
      final mock = _MockRetryClient([_status(520)]);
      final client = _buildClient(mock);

      await expectLater(
        () => client.from('users').insert(const {'name': 'foo'}),
        throwsA(isA<FirebaseSqlException>()),
      );
      expect(mock.callCount, 1);
    });

    test('GET retries on 503 then succeeds', () async {
      final mock = _MockRetryClient([_status(503), _ok()]);
      final client = _buildClient(mock);

      final result = await client.from('users').select();

      expect(result, isEmpty);
      expect(mock.callCount, 2);
      expect(mock.requests[0].headers['x-retry-count'], isNull);
      expect(mock.requests[1].headers['x-retry-count'], '1');
    });

    test('GET does not retry on non-520 error (e.g., 400)', () async {
      final mock = _MockRetryClient([_status(400)]);
      final client = _buildClient(mock);

      await expectLater(
        () => client.from('users').select(),
        throwsA(isA<FirebaseSqlException>()),
      );
      expect(mock.callCount, 1);
    });

    test('GET retries on network error (SocketException)', () async {
      final mock = _MockRetryClient([_networkError(), _ok()]);
      final client = _buildClient(mock);

      final result = await client.from('users').select();

      expect(result, isEmpty);
      expect(mock.callCount, 2);
      expect(mock.requests[1].headers['x-retry-count'], '1');
    });

    test('POST does not retry on network error', () async {
      final mock = _MockRetryClient([_networkError()]);
      final client = _buildClient(mock);

      await expectLater(
        () => client.from('users').insert(const {'name': 'foo'}),
        throwsA(isA<SocketException>()),
      );
      expect(mock.callCount, 1);
    });

    test('exhausts all 3 retries (4 total calls) then throws on 520', () async {
      final mock = _MockRetryClient([
        _status(520),
        _status(520),
        _status(520),
        _status(520),
      ]);
      final client = _buildClient(mock);

      await expectLater(
        () => client.from('users').select(),
        throwsA(isA<FirebaseSqlException>()),
      );
      expect(mock.callCount, 4);
    });

    test('.retry(enabled: false) disables retry per-request', () async {
      final mock = _MockRetryClient([_status(520)]);
      final client = _buildClient(mock);

      await expectLater(
        () => client.from('users').select().retry(enabled: false),
        throwsA(isA<FirebaseSqlException>()),
      );
      expect(mock.callCount, 1);
    });

    test(
      'GET exhausts retries on repeated network errors then rethrows',
      () async {
        final mock = _MockRetryClient([
          _networkError(),
          _networkError(),
          _networkError(),
          _networkError(),
        ]);
        final client = _buildClient(mock);

        await expectLater(
          () => client.from('users').select(),
          throwsA(isA<SocketException>()),
        );
        expect(mock.callCount, 4);
      },
    );

    test(
      'GET retries on 520 but aborts before exhausting all retries',
      () async {
        final mock = _MockRetryClient([_status(520), _status(520), _ok()]);
        final client = _buildClient(mock);

        final completer = Completer<void>();
        // Abort after the first retry
        Timer(const Duration(milliseconds: 300), completer.complete);

        await expectLater(
          () => client
              .from('users')
              .select()
              .retry(enabled: true)
              .abortSignal(completer.future),
          throwsA(isA<RequestAbortedException>()),
        );

        // Verify that only 1 retry was made before abort
        // (not all 3 retries exhausted)
        expect(mock.callCount, 2);
      },
    );
  });

  group('retry config propagation through builder chain', () {
    test('count() preserves per-request retry(enabled: false)', () async {
      final mock = _MockRetryClient([_status(520)]);
      final client = _buildClient(mock);

      await expectLater(
        () => client
            .from('users')
            .select()
            .retry(enabled: false)
            .count(CountOption.exact),
        throwsA(isA<FirebaseSqlException>()),
      );

      expect(mock.callCount, 1);
    });
  });
}
