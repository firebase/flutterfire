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

import 'dart:typed_data' show Uint8List;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show BaseClient, BaseRequest, StreamedResponse;

import 'contains_header.dart' show containsHeader;

class RecordingHttpClient extends BaseClient {
  final List<BaseRequest> requests = [];

  String responseBody = '[]';

  Map<String, String> responseHeaders = const {
    'content-type': 'application/json',
    'content-range': '0-0/0',
  };

  @override
  Future<StreamedResponse> send(BaseRequest request) async {
    requests.add(request);
    await request.finalize().drain<void>();
    final body = switch (_determineReturnType(request)) {
      _ReturnType.map => responseBody == '[]' ? '{}' : responseBody,
      _ReturnType.list => responseBody,
    };
    return StreamedResponse(
      Stream.value(Uint8List.fromList(body.codeUnits)),
      200,
      request: request,
      headers: responseHeaders,
    );
  }

  _ReturnType _determineReturnType(BaseRequest request) {
    final accept = request.headers['accept'] ?? request.headers['Accept'];
    return switch (accept) {
      String header when header.contains('application/vnd.pgrst.object+json') =>
        _ReturnType.map,
      String header when header.contains('application/geo+json') =>
        _ReturnType.map,
      _ => _ReturnType.list,
    };
  }

  void expectAllRequestsOmitHeader(
    String header, {
    required int expectedCount,
  }) {
    expect(requests, hasLength(expectedCount));
    for (int i = 0; i < expectedCount; i++) {
      expectRequestOmitsHeader(i, header);
    }
  }

  void expectAllRequestsIncludeHeader(
    String header,
    String expectedValue, {
    required int expectedCount,
  }) {
    expect(requests, hasLength(expectedCount));
    for (int i = 0; i < expectedCount; i++) {
      expectRequestIncludesHeader(i, header, expectedValue);
    }
  }

  void expectRequestOmitsHeader(int index, String header) {
    expect(
      index,
      lessThan(requests.length),
      reason:
          'Request index $index is out of range '
          '(${requests.length} requests received)',
    );
    expect(
      requests[index].headers,
      isNot(containsHeader(header)),
      reason: 'requests[$index] should not contain header: $header',
    );
  }

  void expectRequestIncludesHeader(
    int index,
    String header,
    String expectedValue,
  ) {
    expect(
      index,
      lessThan(requests.length),
      reason:
          'Request index $index is out of range '
          '(${requests.length} requests received)',
    );
    expect(
      requests[index].headers,
      containsHeader(header),
      reason: 'requests[$index] should contain header: $header',
    );
    final actualValue = _getHeader(requests[index], header);
    expect(
      actualValue,
      equals(expectedValue),
      reason: 'requests[$index] header $header value does not match expected',
    );
  }

  void expectLastRequestHeaderValue(String header, {String? expectedValue}) {
    final index = requests.length - 1;
    if (index < 0) {
      throw ArgumentError(
        'expectLastRequestAuthToken() cannot be called '
        'when requests.length==0 '
        '(header: $header, expectedValue: $expectedValue)',
      );
    }
    if (expectedValue != null) {
      expectRequestIncludesHeader(index, header, expectedValue);
    } else {
      expectRequestOmitsHeader(index, header);
    }
  }

  static String? _getHeader(BaseRequest request, String header) {
    final target = header.toLowerCase();
    for (final entry in request.headers.entries) {
      if (entry.key.toLowerCase() == target) {
        return entry.value;
      }
    }
    return null;
  }
}

enum _ReturnType { map, list }
