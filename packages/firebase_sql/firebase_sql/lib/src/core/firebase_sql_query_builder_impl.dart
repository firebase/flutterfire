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
    show PostgrestFilterBuilder, PostgrestQueryBuilder;

import 'firebase_sql_builder_context.dart'
    show
        FirebaseSqlBuilderContext,
        FirebaseSqlBuilderContextExtensions,
        FirebaseSqlQueryVerb;
import 'firebase_sql_filter_builder_impl.dart'
    show FirebaseSqlFilterBuilderImpl;
import 'firebase_sql_transform_builder_impl.dart'
    show FirebaseSqlTransformBuilderImpl;
import 'postgrest_converters.dart' show CountOptionToPostgrest;

final class FirebaseSqlQueryBuilderImpl implements FirebaseSqlQueryBuilder {
  final FirebaseSqlBuilderContext<PostgrestQueryBuilder<void>> _context;

  FirebaseSqlQueryBuilderImpl(this._context);

  @override
  FirebaseSqlFilterBuilderImpl<FirebaseSqlList> select([String columns = '*']) {
    final newBuilder = _context.builder.select(columns);
    return FirebaseSqlFilterBuilderImpl<FirebaseSqlList>(
      _context.copyWith(newBuilder, verb: FirebaseSqlQueryVerb.select),
    );
  }

  @override
  FirebaseSqlTransformBuilderImpl<void> insert(
    Object values, {
    bool defaultToNull = true,
  }) {
    final newBuilder = _context.builder.insert(
      values,
      defaultToNull: defaultToNull,
    );
    return FirebaseSqlTransformBuilderImpl<void>(
      _context.copyWith(newBuilder, verb: FirebaseSqlQueryVerb.insert),
    );
  }

  @override
  FirebaseSqlTransformBuilderImpl<void> upsert(
    Object values, {
    String? onConflict,
    bool ignoreDuplicates = false,
    bool defaultToNull = true,
  }) {
    final newBuilder = _context.builder.upsert(
      values,
      onConflict: onConflict,
      ignoreDuplicates: ignoreDuplicates,
      defaultToNull: defaultToNull,
    );
    return FirebaseSqlTransformBuilderImpl<void>(
      _context.copyWith(newBuilder, verb: FirebaseSqlQueryVerb.upsert),
    );
  }

  @override
  FirebaseSqlFilterBuilderImpl<void> update(Map<dynamic, dynamic> values) {
    final newBuilder = _context.builder.update(values);
    return FirebaseSqlFilterBuilderImpl<void>(
      _context.copyWith(newBuilder, verb: FirebaseSqlQueryVerb.update),
    );
  }

  @override
  FirebaseSqlFilterBuilderImpl<void> delete() {
    final newBuilder = _context.builder.delete();
    return FirebaseSqlFilterBuilderImpl<void>(
      _context.copyWith(newBuilder, verb: FirebaseSqlQueryVerb.delete),
    );
  }

  @override
  FirebaseSqlFilterBuilderImpl<int> count([
    CountOption option = CountOption.exact,
  ]) {
    final PostgrestFilterBuilder<int> newBuilder = _context.builder.count(
      option.toPostgrest(),
    );
    return FirebaseSqlFilterBuilderImpl<int>(
      _context.copyWith(newBuilder, verb: FirebaseSqlQueryVerb.count),
    );
  }
}
