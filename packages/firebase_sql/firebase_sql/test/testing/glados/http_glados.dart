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

import 'package:firebase_sql/firebase_sql.dart'
    show FirebaseSqlHttpClientFactory;
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_test/flutter_test.dart' show Fake;
import 'package:glados/glados.dart';
import 'package:http/http.dart' show Client;

extension HttpAny on Any {
  Generator<int> get httpStatusCode => choose(_httpStatusCodes);

  Generator<int> get tcpPort => intInRange(1, 65535);

  Generator<Client> get httpClient => this.int.map(FakeHttpClient.new);

  Generator<FirebaseSqlHttpClientFactory> get httpClientFactory =>
      choose(_fakeHttpClientFactories);
}

Client _fakeHttpClientFactory0() => FakeHttpClient();
Client _fakeHttpClientFactory1() => FakeHttpClient(1);
Client _fakeHttpClientFactory2() => FakeHttpClient(2);
Client _fakeHttpClientFactory3() => FakeHttpClient(3);
Client _fakeHttpClientFactory4() => FakeHttpClient(4);

const List<FirebaseSqlHttpClientFactory> _fakeHttpClientFactories = [
  _fakeHttpClientFactory0,
  _fakeHttpClientFactory1,
  _fakeHttpClientFactory2,
  _fakeHttpClientFactory3,
  _fakeHttpClientFactory4,
];

@immutable
final class FakeHttpClient extends Fake implements Client {
  final int id;
  FakeHttpClient([this.id = 0]);

  @override
  void close() {}

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FakeHttpClient &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => Object.hash(FakeHttpClient, id);

  @override
  String toString() => 'FakeHttpClient($id)';
}

const List<int> _httpStatusCodes = [
  // 1xx Informational
  100, // Continue
  101, // Switching Protocols
  102, // Processing
  103, // Early Hints
  // 2xx Success
  200, // OK
  201, // Created
  202, // Accepted
  203, // Non-Authoritative Information
  204, // No Content
  205, // Reset Content
  206, // Partial Content
  207, // Multi-Status
  208, // Already Reported
  226, // IM Used
  // 3xx Redirection
  300, // Multiple Choices
  301, // Moved Permanently
  302, // Found
  303, // See Other
  304, // Not Modified
  305, // Use Proxy
  307, // Temporary Redirect
  308, // Permanent Redirect
  // 4xx Client Error
  400, // Bad Request
  401, // Unauthorized
  402, // Payment Required
  403, // Forbidden
  404, // Not Found
  405, // Method Not Allowed
  406, // Not Acceptable
  407, // Proxy Authentication Required
  408, // Request Timeout
  409, // Conflict
  410, // Gone
  411, // Length Required
  412, // Precondition Failed
  413, // Payload Too Large
  414, // URI Too Long
  415, // Unsupported Media Type
  416, // Range Not Satisfiable
  417, // Expectation Failed
  418, // I'm a teapot
  421, // Misdirected Request
  422, // Unprocessable Content
  423, // Locked
  424, // Failed Dependency
  425, // Too Early
  426, // Upgrade Required
  428, // Precondition Required
  429, // Too Many Requests
  431, // Request Header Fields Too Large
  451, // Unavailable For Legal Reasons
  // 5xx Server Error
  500, // Internal Server Error
  501, // Not Implemented
  502, // Bad Gateway
  503, // Service Unavailable
  504, // Gateway Timeout
  505, // HTTP Version Not Supported
  506, // Variant Also Negotiates
  507, // Insufficient Storage
  508, // Loop Detected
  510, // Not Extended
  511, // Network Authentication Required
];
