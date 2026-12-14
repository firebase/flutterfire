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

import 'dart:async' show Future, FutureOr, Zone;

import 'package:firebase_sql/firebase_sql.dart';
import 'package:postgrest/postgrest.dart'
    show PostgrestBuilder, PostgrestException;

import 'error_mapper.dart' show mapHttpErrorToFirebaseSqlException;
import 'firebase_sql_builder_context.dart'
    show
        FirebaseSqlBuilderContext,
        FirebaseSqlBuilderContextExtensions,
        FirebaseSqlResponseFormat;
import 'firebase_sql_headers.dart' show FirebaseSqlHeaders;
import 'firebase_sql_http_client.dart'
    show
        FirebaseSqlExecutionContext,
        FirebaseSqlExecutionContextZone,
        runWithExecutionContext;

typedef ResultMapper<Tin, Tout> = Tout Function(Tin);

/// Base implementation for a [FirebaseSqlBuilder] whose underlying postgrest
/// result type [P] may be transformed into [T] via `_resultMapper` (for
/// `maybeSingle()`, `count()`, and `withConverter()`).
class FirebaseSqlBuilderImpl<P, T> implements FirebaseSqlBuilder<T> {
  final FirebaseSqlBuilderContext<PostgrestBuilder<P, Object?, Object?>>
  _context;
  final ResultMapper<P, T> _resultMapper;

  FirebaseSqlBuilderImpl(this._context, ResultMapper<P, T> resultMapper)
    : _resultMapper = resultMapper;

  static FirebaseSqlBuilderImpl<T, T> identity<T>(
    FirebaseSqlBuilderContext<PostgrestBuilder<T, T, T>> context,
  ) => FirebaseSqlBuilderImpl<T, T>(context, _identity);

  static T _identity<T>(T value) => value;

  @override
  FirebaseSqlBuilder<T> retry({bool enabled = true}) {
    return FirebaseSqlBuilderImpl<P, T>(
      _context.copyWith(_context.builder, retryEnabled: enabled),
      _resultMapper,
    );
  }

  @override
  FirebaseSqlBuilder<T> abortSignal(Future<void> abortSignal) {
    return FirebaseSqlBuilderImpl<P, T>(
      _context.copyWith(_context.builder, abortSignal: abortSignal),
      _resultMapper,
    );
  }

  @override
  FirebaseSqlBuilder<T> setHeader(String key, String value) {
    FirebaseSqlHeaders.validateHeaderName(key);
    final newBuilder = _context.builder.setHeader(key, value);
    return FirebaseSqlBuilderImpl<P, T>(
      _context.copyWith(newBuilder),
      _resultMapper,
    );
  }

  @override
  FirebaseSqlBuilder<T> stripNulls() {
    if (_context.responseFormat == FirebaseSqlResponseFormat.csv) {
      throw FirebaseSqlException(
        code: FirebaseSqlErrorCode.invalidArgument,
        message: 'stripNulls() cannot be used with csv().',
        category: FirebaseSqlExceptionCategory.sqlClient,
      );
    }
    return FirebaseSqlBuilderImpl<P, T>(
      _context.copyWith(_context.builder, stripNulls: true),
      _resultMapper,
    );
  }

  @override
  FirebaseSqlBuilder<OperationResult<T>> count([
    CountOption count = CountOption.exact,
  ]) {
    final prevMapper = _resultMapper;
    return FirebaseSqlBuilderImpl<P, OperationResult<T>>(
      _context.copyWith(_context.builder, countOption: count),
      (raw) {
        final data = prevMapper(raw);
        final totalCount = _readCountFromExecutionContext();
        return OperationResult<T>(data: data, count: totalCount);
      },
    );
  }

  @override
  FirebaseSqlBuilder<U> withConverter<U>(FirebaseSqlConverter<U, T> converter) {
    final prevMapper = _resultMapper;
    return FirebaseSqlBuilderImpl<P, U>(
      _context,
      (raw) => converter(prevMapper(raw)),
    );
  }

  static int _readCountFromExecutionContext() {
    final exec = Zone.current.executionContext;
    final headers = exec?.lastResponseHeaders;
    String? contentRange;
    if (headers != null) {
      for (final entry in headers.entries) {
        if (entry.key.toLowerCase() == 'content-range') {
          contentRange = entry.value;
          break;
        }
      }
    }
    if (contentRange != null) {
      final slashIndex = contentRange.lastIndexOf('/');
      if (slashIndex != -1) {
        final totalStr = contentRange.substring(slashIndex + 1).trim();
        if (totalStr != '*') {
          final parsed = int.tryParse(totalStr);
          if (parsed != null) {
            return parsed;
          }
        }
      }
    }
    throw FirebaseSqlException(
      code: FirebaseSqlErrorCode.other,
      message: 'Server did not return a valid Content-Range count header.',
      category: FirebaseSqlExceptionCategory.sqlPlatform,
      status: exec?.lastStatusCode,
    );
  }

  Future<T> get _future async {
    final callerTrace = StackTrace.current;
    if (_context.isTerminated()) {
      throw FirebaseSqlException(
        code: FirebaseSqlErrorCode.terminated,
        message: 'The Firebase SQL client has been terminated.',
        category: FirebaseSqlExceptionCategory.sqlClient,
        stackTrace: callerTrace,
      );
    }

    final execContext = FirebaseSqlExecutionContext(
      retryEnabled: _context.retryEnabled,
      abortSignal: _context.abortSignal,
      countOption: _context.countOption,
      stripNulls: _context.stripNulls,
      useHeadMethod: _context.responseFormat == FirebaseSqlResponseFormat.head,
    );

    return runWithExecutionContext(execContext, () async {
      final P result;
      try {
        result = await _context.builder;
      } on PostgrestException catch (error, stackTrace) {
        final combinedTrace = StackTrace.fromString(
          '$stackTrace\n$callerTrace',
        );
        final statusCode =
            execContext.lastStatusCode ?? int.tryParse(error.code ?? '') ?? 0;
        Error.throwWithStackTrace(
          mapHttpErrorToFirebaseSqlException(
            statusCode: statusCode,
            reasonPhrase: execContext.lastReasonPhrase,
            rawBody: execContext.lastErrorBody,
            fallbackMessage: error.message,
            stackTrace: combinedTrace,
          ),
          combinedTrace,
        );
      } on Object catch (error, stackTrace) {
        final combinedTrace = StackTrace.fromString(
          '$stackTrace\n$callerTrace',
        );
        if (error is FirebaseSqlException && error.stackTrace == null) {
          Error.throwWithStackTrace(
            FirebaseSqlException(
              message: error.message,
              code: error.code,
              details: error.details,
              hint: error.hint,
              category: error.category,
              status: error.status,
              stackTrace: combinedTrace,
            ),
            combinedTrace,
          );
        }
        Error.throwWithStackTrace(error, combinedTrace);
      }

      try {
        return _resultMapper(result);
      } on FirebaseSqlException catch (error, stackTrace) {
        final combinedTrace = StackTrace.fromString(
          '$stackTrace\n$callerTrace',
        );
        Error.throwWithStackTrace(
          FirebaseSqlException(
            message: error.message,
            code: error.code,
            details: error.details,
            hint: error.hint,
            category: error.category,
            status: error.status,
            stackTrace: combinedTrace,
          ),
          combinedTrace,
        );
      } on Object catch (error, stackTrace) {
        Error.throwWithStackTrace(
          error,
          StackTrace.fromString('$stackTrace\n$callerTrace'),
        );
      }
    });
  }

  @override
  Stream<T> asStream() => _future.asStream();

  @override
  Future<T> catchError(Function onError, {bool Function(Object error)? test}) =>
      _future.catchError(onError, test: test);

  @override
  Future<U> then<U>(
    FutureOr<U> Function(T value) onValue, {
    Function? onError,
  }) => _future.then(onValue, onError: onError);

  @override
  Future<T> timeout(Duration timeLimit, {FutureOr<T> Function()? onTimeout}) =>
      _future.timeout(timeLimit, onTimeout: onTimeout);

  @override
  Future<T> whenComplete(FutureOr<void> Function() action) =>
      _future.whenComplete(action);
}
