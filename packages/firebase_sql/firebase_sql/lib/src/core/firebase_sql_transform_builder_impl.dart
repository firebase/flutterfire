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

import 'package:firebase_sql/firebase_sql.dart';
import 'package:postgrest/postgrest.dart'
    show
        PostgrestBuilder,
        PostgrestFilterBuilder,
        PostgrestTransformBuilder,
        RawPostgrestBuilder;

import 'firebase_sql_builder_context.dart'
    show
        FirebaseSqlBuilderContext,
        FirebaseSqlBuilderContextExtensions,
        FirebaseSqlQueryVerb,
        FirebaseSqlResponseFormat;
import 'firebase_sql_builder_impl.dart' show FirebaseSqlBuilderImpl;
import 'firebase_sql_filter_builder_impl.dart'
    show FirebaseSqlFilterBuilderImpl;
import 'firebase_sql_headers.dart' show FirebaseSqlHeaders;
import 'postgrest_converters.dart' show ExplainFormatToPostgrest;

class FirebaseSqlTransformBuilderImpl<T> extends FirebaseSqlBuilderImpl<T, T>
    implements FirebaseSqlTransformBuilder<T> {
  final FirebaseSqlBuilderContext<PostgrestTransformBuilder<T>> _context;

  FirebaseSqlTransformBuilderImpl(this._context)
    : super(_context, _identityMapper);

  static T _identityMapper<T>(T value) => value;

  @override
  FirebaseSqlTransformBuilderImpl<T> retry({bool enabled = true}) {
    return FirebaseSqlTransformBuilderImpl<T>(
      _context.copyWith(_context.builder, retryEnabled: enabled),
    );
  }

  @override
  FirebaseSqlTransformBuilderImpl<T> abortSignal(Future<void> abortSignal) {
    return FirebaseSqlTransformBuilderImpl<T>(
      _context.copyWith(_context.builder, abortSignal: abortSignal),
    );
  }

  @override
  FirebaseSqlTransformBuilderImpl<T> setHeader(String key, String value) {
    FirebaseSqlHeaders.validateHeaderName(key);
    final newBuilder = _context.builder.setHeader(key, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlTransformBuilderImpl<T> stripNulls() {
    return FirebaseSqlTransformBuilderImpl<T>(
      _context.copyWith(_context.builder, stripNulls: true),
    );
  }

  @override
  FirebaseSqlFilterBuilderImpl<FirebaseSqlList> select([String columns = '*']) {
    final newBuilder = PostgrestFilterBuilder<FirebaseSqlList>(
      _context.builder.select(columns),
    );
    return FirebaseSqlFilterBuilderImpl<FirebaseSqlList>(
      _context.copyWith(newBuilder),
    );
  }

  @override
  FirebaseSqlTransformBuilderImpl<T> order(
    String column, {
    bool ascending = true,
    bool? nullsFirst,
    String? referencedTable,
  }) {
    final newBuilder = _context.builder.order(
      column,
      ascending: ascending,
      nullsFirst: nullsFirst ?? !ascending,
      referencedTable: referencedTable,
    );
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlTransformBuilderImpl<T> limit(
    int count, {
    String? referencedTable,
  }) {
    final newBuilder = _context.builder.limit(
      count,
      referencedTable: referencedTable,
    );
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlTransformBuilderImpl<T> range(
    int from,
    int to, {
    String? referencedTable,
  }) {
    final newBuilder = _context.builder.range(
      from,
      to,
      referencedTable: referencedTable,
    );
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlBuilder<FirebaseSqlMap> single() {
    final newBuilder = _context.builder.single();
    return _toTerminalBuilder<FirebaseSqlMap>(
      newBuilder,
      responseFormat: FirebaseSqlResponseFormat.single,
    );
  }

  @override
  FirebaseSqlBuilder<FirebaseSqlMap?> maybeSingle() {
    return FirebaseSqlBuilderImpl<T, FirebaseSqlMap?>(
      _context.copyWith(
        _context.builder,
        responseFormat: FirebaseSqlResponseFormat.maybeSingle,
      ),
      _unwrapMaybeSingle,
    );
  }

  static FirebaseSqlMap? _unwrapMaybeSingle(Object? raw) {
    if (raw == null) {
      return null;
    }
    if (raw is List) {
      if (raw.isEmpty) {
        return null;
      }
      if (raw.length == 1) {
        final first = raw.first;
        if (first is Map) {
          return FirebaseSqlMap.from(first);
        }
        throw FirebaseSqlException(
          code: FirebaseSqlErrorCode.other,
          message: 'Expected row object in maybeSingle() response.',
          category: FirebaseSqlExceptionCategory.sqlClient,
        );
      }
      throw FirebaseSqlException(
        code: 'PGRST116',
        message: 'JSON object requested, multiple (or no) rows returned',
        details: 'The result contains ${raw.length} rows',
        status: 406,
      );
    }
    if (raw is Map) {
      return FirebaseSqlMap.from(raw);
    }
    throw FirebaseSqlException(
      code: FirebaseSqlErrorCode.other,
      message: 'Expected a JSON array or object for maybeSingle().',
      category: FirebaseSqlExceptionCategory.sqlClient,
    );
  }

  @override
  FirebaseSqlBuilder<String> csv() {
    if (_context.stripNulls) {
      throw FirebaseSqlException(
        code: FirebaseSqlErrorCode.invalidArgument,
        message: 'stripNulls() cannot be used with csv().',
        category: FirebaseSqlExceptionCategory.sqlClient,
      );
    }
    final newBuilder = _context.builder.csv();
    return _toTerminalBuilder<String>(
      newBuilder,
      responseFormat: FirebaseSqlResponseFormat.csv,
    );
  }

  @override
  FirebaseSqlBuilder<void> head() {
    final newBuilder = _context.builder.head();
    return _toTerminalBuilder<void>(
      newBuilder,
      responseFormat: FirebaseSqlResponseFormat.head,
    );
  }

  @override
  FirebaseSqlBuilder<FirebaseSqlMap> geojson() {
    final newBuilder = _context.builder.geojson();
    return _toTerminalBuilder<FirebaseSqlMap>(
      newBuilder,
      responseFormat: FirebaseSqlResponseFormat.geojson,
    );
  }

  @override
  FirebaseSqlTransformBuilderImpl<T> maxAffected(int value) {
    final allowed =
        _context.verb == FirebaseSqlQueryVerb.update ||
        _context.verb == FirebaseSqlQueryVerb.delete ||
        _context.verb == FirebaseSqlQueryVerb.rpc;
    if (!allowed) {
      throw FirebaseSqlException(
        code: FirebaseSqlErrorCode.invalidArgument,
        message:
            'maxAffected() is only supported on update, delete, and rpc operations.',
        category: FirebaseSqlExceptionCategory.sqlClient,
      );
    }
    final newBuilder = _context.builder.maxAffected(value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlBuilder<String> explain({
    bool analyze = false,
    bool verbose = false,
    bool settings = false,
    bool buffers = false,
    bool wal = false,
    ExplainFormat format = ExplainFormat.text,
  }) {
    final newBuilder = _context.builder.explain(
      analyze: analyze,
      verbose: verbose,
      settings: settings,
      buffers: buffers,
      wal: wal,
      format: format.toPostgrest(),
    );
    return _toTerminalBuilder<String>(
      newBuilder,
      responseFormat: FirebaseSqlResponseFormat.explain,
    );
  }

  FirebaseSqlTransformBuilderImpl<U> _copyWith<U>(
    PostgrestTransformBuilder<U> builder,
  ) => FirebaseSqlTransformBuilderImpl<U>(_context.copyWith(builder));

  FirebaseSqlBuilderImpl<U, U> _toTerminalBuilder<U>(
    PostgrestBuilder<U, U, U> builder, {
    required FirebaseSqlResponseFormat responseFormat,
  }) {
    final normalized = builder is RawPostgrestBuilder<U, U, U>
        ? builder.withConverter<U>(_identityMapper)
        : builder;
    return FirebaseSqlBuilderImpl.identity<U>(
      _context.copyWith(normalized, responseFormat: responseFormat),
    );
  }
}
