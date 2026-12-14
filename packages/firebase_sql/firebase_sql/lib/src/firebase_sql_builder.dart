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

part 'firebase_sql_filter_builder.dart';
part 'firebase_sql_query_builder.dart';
part 'firebase_sql_transform_builder.dart';

abstract interface class FirebaseSqlBuilder<T> implements Future<T> {
  FirebaseSqlBuilder<T> retry({bool enabled = true});

  FirebaseSqlBuilder<T> abortSignal(Future<void> abortSignal);

  FirebaseSqlBuilder<T> setHeader(String key, String value);

  FirebaseSqlBuilder<T> stripNulls();

  FirebaseSqlBuilder<OperationResult<T>> count([
    CountOption count = CountOption.exact,
  ]);

  FirebaseSqlBuilder<U> withConverter<U>(FirebaseSqlConverter<U, T> converter);
}
