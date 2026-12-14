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

part of 'firebase_sql_builder.dart';

abstract interface class FirebaseSqlFilterBuilder<T>
    extends FirebaseSqlTransformBuilder<T> {
  FirebaseSqlFilterBuilder<T> not(
    String column,
    String operator,
    Object? value,
  );

  FirebaseSqlFilterBuilder<T> or(String filters, {String? referencedTable});

  FirebaseSqlFilterBuilder<T> eq(String column, Object value);

  FirebaseSqlFilterBuilder<T> neq(String column, Object value);

  FirebaseSqlFilterBuilder<T> gt(String column, Object value);

  FirebaseSqlFilterBuilder<T> gte(String column, Object value);

  FirebaseSqlFilterBuilder<T> lt(String column, Object value);

  FirebaseSqlFilterBuilder<T> lte(String column, Object value);

  FirebaseSqlFilterBuilder<T> like(String column, String pattern);

  FirebaseSqlFilterBuilder<T> likeAllOf(String column, List<String> patterns);

  FirebaseSqlFilterBuilder<T> likeAnyOf(String column, List<String> patterns);

  FirebaseSqlFilterBuilder<T> ilike(String column, String pattern);

  FirebaseSqlFilterBuilder<T> ilikeAllOf(String column, List<String> patterns);

  FirebaseSqlFilterBuilder<T> ilikeAnyOf(String column, List<String> patterns);

  FirebaseSqlFilterBuilder<T> isFilter(String column, bool? value);

  FirebaseSqlFilterBuilder<T> inFilter(String column, List<dynamic> values);

  FirebaseSqlFilterBuilder<T> notInFilter(String column, List<dynamic> values);

  FirebaseSqlFilterBuilder<T> contains(String column, Object value);

  FirebaseSqlFilterBuilder<T> containedBy(String column, Object value);

  FirebaseSqlFilterBuilder<T> rangeLt(String column, String range);

  FirebaseSqlFilterBuilder<T> rangeGt(String column, String range);

  FirebaseSqlFilterBuilder<T> rangeGte(String column, String range);

  FirebaseSqlFilterBuilder<T> rangeLte(String column, String range);

  FirebaseSqlFilterBuilder<T> rangeAdjacent(String column, String range);

  FirebaseSqlFilterBuilder<T> overlaps(String column, Object value);

  FirebaseSqlFilterBuilder<T> textSearch(
    String column,
    String query, {
    String? config,
    TextSearchType? type,
  });

  FirebaseSqlFilterBuilder<T> filter(
    String column,
    String operator,
    Object? value,
  );

  FirebaseSqlFilterBuilder<T> match(Map<String, Object> query);

  FirebaseSqlFilterBuilder<T> matchRegex(String column, String pattern);

  FirebaseSqlFilterBuilder<T> imatchRegex(String column, String pattern);

  FirebaseSqlFilterBuilder<T> isDistinct(String column, Object? value);

  @override
  FirebaseSqlFilterBuilder<T> retry({bool enabled = true});

  @override
  FirebaseSqlFilterBuilder<T> abortSignal(Future<void> abortSignal);

  @override
  FirebaseSqlFilterBuilder<T> setHeader(String key, String value);

  @override
  FirebaseSqlFilterBuilder<T> stripNulls();
}
