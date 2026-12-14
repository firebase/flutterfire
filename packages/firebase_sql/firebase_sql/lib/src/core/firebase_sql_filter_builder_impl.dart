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
import 'package:postgrest/postgrest.dart' show PostgrestFilterBuilder;

import 'firebase_sql_builder_context.dart'
    show FirebaseSqlBuilderContext, FirebaseSqlBuilderContextExtensions;
import 'firebase_sql_headers.dart' show FirebaseSqlHeaders;
import 'firebase_sql_transform_builder_impl.dart'
    show FirebaseSqlTransformBuilderImpl;
import 'postgrest_converters.dart' show TextSearchTypeToPostgrest;

final class FirebaseSqlFilterBuilderImpl<T>
    extends FirebaseSqlTransformBuilderImpl<T>
    implements FirebaseSqlFilterBuilder<T> {
  final FirebaseSqlBuilderContext<PostgrestFilterBuilder<T>> _context;

  FirebaseSqlFilterBuilderImpl(this._context) : super(_context);

  @override
  FirebaseSqlFilterBuilderImpl<T> not(
    String column,
    String operator,
    Object? value,
  ) {
    final newBuilder = _context.builder.not(column, operator, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> or(
    String filters, {
    String? referencedTable,
  }) {
    final newBuilder = _context.builder.or(
      filters,
      referencedTable: referencedTable,
    );
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> eq(String column, Object value) {
    final newBuilder = _context.builder.eq(column, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> neq(String column, Object value) {
    final newBuilder = _context.builder.neq(column, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> gt(String column, Object value) {
    final newBuilder = _context.builder.gt(column, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> gte(String column, Object value) {
    final newBuilder = _context.builder.gte(column, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> lt(String column, Object value) {
    final newBuilder = _context.builder.lt(column, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> lte(String column, Object value) {
    final newBuilder = _context.builder.lte(column, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> like(String column, String pattern) {
    final newBuilder = _context.builder.like(column, pattern);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> likeAllOf(
    String column,
    List<String> patterns,
  ) {
    final newBuilder = _context.builder.likeAllOf(column, patterns);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> likeAnyOf(
    String column,
    List<String> patterns,
  ) {
    final newBuilder = _context.builder.likeAnyOf(column, patterns);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> ilike(String column, String pattern) {
    final newBuilder = _context.builder.ilike(column, pattern);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> ilikeAllOf(
    String column,
    List<String> patterns,
  ) {
    final newBuilder = _context.builder.ilikeAllOf(column, patterns);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> ilikeAnyOf(
    String column,
    List<String> patterns,
  ) {
    final newBuilder = _context.builder.ilikeAnyOf(column, patterns);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> isFilter(String column, bool? value) {
    final newBuilder = _context.builder.isFilter(column, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> inFilter(
    String column,
    List<dynamic> values,
  ) {
    final newBuilder = _context.builder.inFilter(column, values);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> notInFilter(
    String column,
    List<dynamic> values,
  ) {
    final newBuilder = _context.builder.not(column, 'in', values);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> contains(String column, Object value) {
    final newBuilder = _context.builder.contains(column, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> containedBy(String column, Object value) {
    final newBuilder = _context.builder.containedBy(column, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> rangeLt(String column, String range) {
    final newBuilder = _context.builder.rangeLt(column, range);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> rangeGt(String column, String range) {
    final newBuilder = _context.builder.rangeGt(column, range);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> rangeGte(String column, String range) {
    final newBuilder = _context.builder.rangeGte(column, range);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> rangeLte(String column, String range) {
    final newBuilder = _context.builder.rangeLte(column, range);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> rangeAdjacent(String column, String range) {
    final newBuilder = _context.builder.rangeAdjacent(column, range);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> overlaps(String column, Object value) {
    final newBuilder = _context.builder.overlaps(column, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> textSearch(
    String column,
    String query, {
    String? config,
    TextSearchType? type,
  }) {
    final newBuilder = _context.builder.textSearch(
      column,
      query,
      config: config,
      type: type?.toPostgrest(),
    );
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> filter(
    String column,
    String operator,
    Object? value,
  ) {
    final newBuilder = _context.builder.filter(column, operator, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> match(Map<String, Object> query) {
    final newBuilder = _context.builder.match(query);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> matchRegex(String column, String pattern) {
    final newBuilder = _context.builder.matchRegex(column, pattern);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> imatchRegex(String column, String pattern) {
    final newBuilder = _context.builder.imatchRegex(column, pattern);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> isDistinct(String column, Object? value) {
    final newBuilder = _context.builder.isDistinct(column, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> retry({bool enabled = true}) {
    return FirebaseSqlFilterBuilderImpl<T>(
      _context.copyWith(_context.builder, retryEnabled: enabled),
    );
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> abortSignal(Future<void> abortSignal) {
    return FirebaseSqlFilterBuilderImpl<T>(
      _context.copyWith(_context.builder, abortSignal: abortSignal),
    );
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> setHeader(String key, String value) {
    FirebaseSqlHeaders.validateHeaderName(key);
    final newBuilder = _context.builder.setHeader(key, value);
    return _copyWith(newBuilder);
  }

  @override
  FirebaseSqlFilterBuilderImpl<T> stripNulls() {
    return FirebaseSqlFilterBuilderImpl<T>(
      _context.copyWith(_context.builder, stripNulls: true),
    );
  }

  FirebaseSqlFilterBuilderImpl<T> _copyWith(
    PostgrestFilterBuilder<T> builder,
  ) => FirebaseSqlFilterBuilderImpl<T>(_context.copyWith(builder));
}
