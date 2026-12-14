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

import 'package:flutter/foundation.dart' show immutable, mapEquals;
import 'package:http/http.dart' show Client;

/// Factory used to create the underlying HTTP [Client] for a new `FirebaseSql`
/// instance.
///
/// The returned [Client] is owned by the created instance and closed when
/// `FirebaseSql.terminate()` is called.
typedef FirebaseSqlHttpClientFactory = Client Function();

/// Optional per-instance settings applied once when a `FirebaseSql` instance is
/// first created.
@immutable
final class FirebaseSqlSettings {
  /// Custom HTTP headers sent on every request made by the instance.
  final Map<String, String> headers;

  /// Optional factory used to create the underlying HTTP [Client] when a new
  /// instance is initialized. Not invoked when returning a cached instance.
  final FirebaseSqlHttpClientFactory? httpClientFactory;

  /// Creates [FirebaseSqlSettings].
  const FirebaseSqlSettings({this.headers = const {}, this.httpClientFactory});

  /// Exact equality: case-sensitive header names and exact values
  /// without trimming, plus Dart function equality for the factory.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FirebaseSqlSettings &&
          mapEquals(headers, other.headers) &&
          httpClientFactory == other.httpClientFactory;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(
      headers.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    httpClientFactory,
  );
}
