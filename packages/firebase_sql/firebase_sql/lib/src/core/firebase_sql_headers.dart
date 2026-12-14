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

import '../firebase_sql_exception.dart'
    show
        FirebaseSqlErrorCode,
        FirebaseSqlException,
        FirebaseSqlExceptionCategory;
import '../firebase_sql_version.dart' show packageVersion;
import '../util/platform_info_web.dart'
    if (dart.library.io) '../util/platform_info_io.dart'
    as platform_info;

abstract final class FirebaseSqlHeaders {
  static const authToken = 'x-firebase-auth-token';
  static const appCheck = 'x-firebase-appcheck';
  static const gmpId = 'x-firebase-gmpid';
  static const googApiClient = 'x-goog-api-client';
  static const clientVersion = 'x-client-version';

  static const Set<String> firebaseTransportHeaders = {
    authToken,
    appCheck,
    gmpId,
    googApiClient,
    clientVersion,
  };

  /// Lowercased HTTP header keys forbidden on the wire for FSQL SDK.
  /// Stripped in transport and rejected in settings / `setHeader()`.
  static const Set<String> forbidden = {
    'x-firebase-sqlconnect-affinity',
    'x-goog-request-params',
    'x-firebase-client',
    'x-firebase-client-log-type',
    'authorization',
    'x-firebase-auth-impersonate',
  };

  /// Lowercased PostgREST-managed HTTP header keys reserved for internal SDK use.
  /// Rejected in settings / `setHeader()`, but NOT stripped on the wire because
  /// `postgrest` / `FirebaseSqlHttpClient` attaches them before sending.
  static const Set<String> postgrestReserved = {
    'accept-profile',
    'content-profile',
    'x-retry-count',
    'prefer',
    'accept',
    'content-type',
    'range',
    'range-unit',
  };

  static const Set<String> all = {
    ...firebaseTransportHeaders,
    ...forbidden,
    ...postgrestReserved,
  };

  static String get googApiClientValue =>
      'gl-dart/$packageVersion fire/$packageVersion '
      'gl-${platform_info.operatingSystem}';

  static const clientVersionValue = 'flutter/$packageVersion';

  static bool contains(String headerName) =>
      all.contains(headerName.trim().toLowerCase());

  static String validateHeaderName(String headerName) {
    if (contains(headerName)) {
      throw FirebaseSqlException(
        code: FirebaseSqlErrorCode.reservedHeader,
        message: 'Cannot set protected header $headerName.',
        category: FirebaseSqlExceptionCategory.sqlClient,
      );
    }
    return headerName;
  }

  static void validateHeaders(Map<String, String> headers) {
    headers.keys.forEach(validateHeaderName);
  }
}
