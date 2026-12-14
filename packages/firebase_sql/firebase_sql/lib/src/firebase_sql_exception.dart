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

import 'dart:convert' show jsonEncode;

import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart'
    show FirebaseException;
import 'package:flutter/foundation.dart' show immutable;

extension type const FirebaseSqlErrorCode(String rawValue) implements String {
  static const other = FirebaseSqlErrorCode('other');
  static const alreadyInitialized = FirebaseSqlErrorCode('already-initialized');
  static const terminated = FirebaseSqlErrorCode('terminated');
  static const notSupported = FirebaseSqlErrorCode('not-supported');
  static const invalidArgument = FirebaseSqlErrorCode('invalid-argument');
  static const reservedHeader = FirebaseSqlErrorCode('reserved-header');
  static const unauthenticated = FirebaseSqlErrorCode('unauthenticated');
  static const permissionDenied = FirebaseSqlErrorCode('permission-denied');
  static const notFound = FirebaseSqlErrorCode('not-found');
  static const resourceExhausted = FirebaseSqlErrorCode('resource-exhausted');
  static const failedPrecondition = FirebaseSqlErrorCode('failed-precondition');
  static const unimplemented = FirebaseSqlErrorCode('unimplemented');
  static const internal = FirebaseSqlErrorCode('internal');
  static const unavailable = FirebaseSqlErrorCode('unavailable');
  static const deadlineExceeded = FirebaseSqlErrorCode('deadline-exceeded');
}

extension type const FirebaseSqlExceptionCategory(String rawValue)
    implements String {
  // Server errors from the PostgREST API (e.g. code = PGRST106)
  static const sqlPostgrest = FirebaseSqlExceptionCategory('sql-postgrest');

  // Firebase SQL platform specific errors
  static const sqlPlatform = FirebaseSqlExceptionCategory('sql-platform');

  // Firebase SQL client side / SDK errors (e.g. validation, ...)
  static const sqlClient = FirebaseSqlExceptionCategory('sql-client');
}

@immutable
class FirebaseSqlException extends FirebaseException {
  final String? details;
  final String? hint;
  final FirebaseSqlExceptionCategory category;
  final int? status;

  FirebaseSqlException({
    required String super.message,
    super.code,
    this.details,
    this.hint,
    this.category = FirebaseSqlExceptionCategory.sqlPostgrest,
    this.status,
    super.stackTrace,
  }) : super(plugin: 'firebase_sql');

  @override
  String get message => super.message!;

  static String? _normalizeDetails(Object? value) => switch (value) {
    null => null,
    final String s => s,
    final Map<Object?, Object?> m => jsonEncode(m),
    final List<Object?> l => jsonEncode(l),
    _ => value.toString(),
  };

  factory FirebaseSqlException.fromJson(
    Map<String, dynamic> json, {
    String? message,
    int? code,
    String? details,
    FirebaseSqlExceptionCategory? category,
    int? status,
  }) => FirebaseSqlException(
    message: (json['message'] ?? message) as String,
    code: (json['code'] as String?) ?? code?.toString(),
    details: _normalizeDetails(json['details'] ?? details),
    hint: json['hint'] as String?,
    category:
        category ??
        (json['category'] != null
            ? FirebaseSqlExceptionCategory(json['category'] as String)
            : FirebaseSqlExceptionCategory.sqlPostgrest),
    status: status ?? (json['status'] as num?)?.toInt(),
  );

  Map<String, dynamic> toJson() => {
    'message': message,
    'code': code,
    'details': details,
    'hint': hint,
    'category': category,
    if (status != null) 'status': status,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FirebaseSqlException &&
          runtimeType == other.runtimeType &&
          plugin == other.plugin &&
          message == other.message &&
          code == other.code &&
          details == other.details &&
          hint == other.hint &&
          category == other.category &&
          status == other.status;

  @override
  int get hashCode =>
      Object.hash(plugin, message, code, details, hint, category, status);

  @override
  String toString() =>
      'FirebaseSqlException(message: $message, code: $code, details: $details, '
      'hint: $hint, category: $category${status != null ? ', status: $status' : ''})';
}
