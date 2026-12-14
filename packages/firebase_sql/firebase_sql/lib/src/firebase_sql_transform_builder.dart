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

abstract interface class FirebaseSqlTransformBuilder<T>
    extends FirebaseSqlBuilder<T> {
  @override
  FirebaseSqlTransformBuilder<T> retry({bool enabled = true});

  @override
  FirebaseSqlTransformBuilder<T> abortSignal(Future<void> abortSignal);

  @override
  FirebaseSqlTransformBuilder<T> setHeader(String key, String value);

  @override
  FirebaseSqlTransformBuilder<T> stripNulls();

  FirebaseSqlFilterBuilder<FirebaseSqlList> select([String columns = '*']);

  FirebaseSqlTransformBuilder<T> order(
    String column, {
    bool ascending = true,
    bool? nullsFirst,
    String? referencedTable,
  });

  FirebaseSqlTransformBuilder<T> limit(int count, {String? referencedTable});

  FirebaseSqlTransformBuilder<T> range(
    int from,
    int to, {
    String? referencedTable,
  });

  FirebaseSqlBuilder<FirebaseSqlMap> single();

  FirebaseSqlBuilder<FirebaseSqlMap?> maybeSingle();

  FirebaseSqlBuilder<String> csv();

  FirebaseSqlBuilder<void> head();

  FirebaseSqlBuilder<FirebaseSqlMap> geojson();

  FirebaseSqlTransformBuilder<T> maxAffected(int value);

  FirebaseSqlBuilder<String> explain({
    bool analyze = false,
    bool verbose = false,
    bool settings = false,
    bool buffers = false,
    bool wal = false,
    ExplainFormat format = ExplainFormat.text,
  });
}
