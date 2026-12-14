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

abstract interface class FirebaseSqlQueryBuilder {
  FirebaseSqlFilterBuilder<FirebaseSqlList> select([String columns = '*']);

  FirebaseSqlTransformBuilder<void> insert(
    Object values, {
    bool defaultToNull = true,
  });

  FirebaseSqlTransformBuilder<void> upsert(
    Object values, {
    String? onConflict,
    bool ignoreDuplicates = false,
    bool defaultToNull = true,
  });

  FirebaseSqlFilterBuilder<void> update(Map<dynamic, dynamic> values);

  FirebaseSqlFilterBuilder<void> delete();

  FirebaseSqlFilterBuilder<int> count([CountOption option = CountOption.exact]);
}
