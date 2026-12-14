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

import 'dart:convert' show jsonDecode, jsonEncode;

import 'package:firebase_sql/firebase_sql.dart'
    show
        FirebaseSqlErrorCode,
        FirebaseSqlException,
        FirebaseSqlExceptionCategory;

String? _nonEmptyString(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

String? _normalizeDetails(Object? details) {
  final stringDetails = _nonEmptyString(details);
  if (stringDetails != null) {
    return stringDetails;
  }
  if (details is Map || details is List) {
    return jsonEncode(details);
  }
  return null;
}

String _mapPlatformStatusToCode(int status, Object? rpcStatus) {
  if (rpcStatus is String) {
    final trimmed = rpcStatus.trim();
    if (trimmed.isNotEmpty) {
      return trimmed.toLowerCase().replaceAll('_', '-');
    }
  }
  return switch (status) {
    400 => FirebaseSqlErrorCode.invalidArgument,
    401 => FirebaseSqlErrorCode.unauthenticated,
    403 => FirebaseSqlErrorCode.permissionDenied,
    404 => FirebaseSqlErrorCode.notFound,
    429 => FirebaseSqlErrorCode.resourceExhausted,
    500 => FirebaseSqlErrorCode.internal,
    501 => FirebaseSqlErrorCode.unimplemented,
    503 => FirebaseSqlErrorCode.unavailable,
    504 => FirebaseSqlErrorCode.deadlineExceeded,
    _ => FirebaseSqlErrorCode.other,
  };
}

Object? _tryDecodeJson(String? rawBody) {
  if (rawBody == null || rawBody.isEmpty) {
    return null;
  }
  try {
    return jsonDecode(rawBody);
  } catch (_) {
    return null;
  }
}

/// Maps HTTP responses into canonical [FirebaseSqlException] instances across
/// `sql-platform` (Google OnePlatform/ESF, OAuth, gateway/2xx parse errors)
/// and `sql-postgrest` (PostgREST/PostgreSQL envelopes).
FirebaseSqlException mapHttpErrorToFirebaseSqlException({
  required int statusCode,
  String? reasonPhrase,
  String? rawBody,
  String? fallbackMessage,
  StackTrace? stackTrace,
}) {
  final normalizedReason = _nonEmptyString(reasonPhrase);
  final normalizedRawBody = _nonEmptyString(rawBody);
  final normalizedFallback = _nonEmptyString(fallbackMessage);

  if (statusCode >= 200 && statusCode < 300) {
    return FirebaseSqlException(
      code: FirebaseSqlErrorCode.other,
      message:
          normalizedFallback ??
          normalizedRawBody ??
          normalizedReason ??
          'HTTP Error $statusCode',
      details: normalizedReason,
      category: FirebaseSqlExceptionCategory.sqlPlatform,
      status: statusCode,
      stackTrace: stackTrace,
    );
  }

  final decoded = _tryDecodeJson(rawBody);
  final envelopeCandidate = decoded is List && decoded.length == 1
      ? decoded.first
      : decoded;

  // Rule 1: Google OnePlatform / ESF pre-adapter JSON envelopes
  if (envelopeCandidate is Map && envelopeCandidate['error'] is Map) {
    final inner = envelopeCandidate['error'] as Map;
    final code = _mapPlatformStatusToCode(statusCode, inner['status']);
    final message =
        _nonEmptyString(inner['message']) ??
        normalizedReason ??
        'HTTP Error $statusCode';
    return FirebaseSqlException(
      code: code,
      message: message,
      details: _normalizeDetails(inner['details']),
      hint: _nonEmptyString(inner['hint']),
      category: FirebaseSqlExceptionCategory.sqlPlatform,
      status: statusCode,
      stackTrace: stackTrace,
    );
  }

  // Rule 2: OAuth-style platform error
  if (decoded is Map && _nonEmptyString(decoded['error']) != null) {
    final errorStr = decoded['error'] as String;
    final message =
        _nonEmptyString(decoded['error_description']) ??
        _nonEmptyString(decoded['message']) ??
        errorStr;
    return FirebaseSqlException(
      code: _mapPlatformStatusToCode(statusCode, decoded['status']),
      message: message,
      details: _normalizeDetails(decoded['details']),
      hint: _nonEmptyString(decoded['hint']),
      category: FirebaseSqlExceptionCategory.sqlPlatform,
      status: statusCode,
      stackTrace: stackTrace,
    );
  }

  // Rule 3: PostgREST / PostgreSQL error envelope
  if (decoded is Map &&
      _nonEmptyString(decoded['code']) != null &&
      decoded['status'] is! String) {
    final code = decoded['code'] as String;
    final message =
        _nonEmptyString(decoded['message']) ?? normalizedReason ?? code;
    return FirebaseSqlException(
      code: code,
      message: message,
      details: _normalizeDetails(decoded['details']),
      hint: _nonEmptyString(decoded['hint']),
      status: statusCode,
      stackTrace: stackTrace,
    );
  }

  // Rule 4: Fallback platform error (HEAD failures, plain-text gateway errors, etc.)
  final fallbackMsg =
      (decoded is Map ? _nonEmptyString(decoded['message']) : null) ??
      normalizedRawBody ??
      normalizedFallback ??
      normalizedReason ??
      'HTTP Error $statusCode';
  final fallbackDetails = decoded is Map
      ? _normalizeDetails(decoded['details'])
      : decoded is List
      ? _normalizeDetails(decoded)
      : normalizedReason;
  final fallbackHint = decoded is Map ? _nonEmptyString(decoded['hint']) : null;

  return FirebaseSqlException(
    code: _mapPlatformStatusToCode(
      statusCode,
      decoded is Map ? decoded['status'] : null,
    ),
    message: fallbackMsg,
    details: fallbackDetails,
    hint: fallbackHint,
    category: FirebaseSqlExceptionCategory.sqlPlatform,
    status: statusCode,
    stackTrace: stackTrace,
  );
}
