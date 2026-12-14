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

import 'package:firebase_sql/firebase_sql.dart' show CountOption;
import 'package:postgrest/postgrest.dart' show PostgrestBuilder;

enum FirebaseSqlQueryVerb { select, insert, upsert, update, delete, rpc, count }

enum FirebaseSqlResponseFormat {
  json,
  single,
  maybeSingle,
  csv,
  geojson,
  explain,
  head,
}

typedef FirebaseSqlBuilderContext<
  T extends PostgrestBuilder<Object?, Object?, Object?>
> = ({
  T builder,
  FirebaseSqlQueryVerb verb,
  FirebaseSqlResponseFormat responseFormat,
  bool stripNulls,
  CountOption? countOption,
  bool retryEnabled,
  Future<void>? abortSignal,
  bool Function() isTerminated,
});

extension FirebaseSqlBuilderContextExtensions on FirebaseSqlBuilderContext {
  FirebaseSqlBuilderContext<U>
  copyWith<U extends PostgrestBuilder<Object?, Object?, Object?>>(
    U builder, {
    FirebaseSqlQueryVerb? verb,
    FirebaseSqlResponseFormat? responseFormat,
    bool? stripNulls,
    CountOption? countOption,
    bool? retryEnabled,
    Future<void>? abortSignal,
  }) {
    return (
      builder: builder,
      verb: verb ?? this.verb,
      responseFormat: responseFormat ?? this.responseFormat,
      stripNulls: stripNulls ?? this.stripNulls,
      countOption: countOption ?? this.countOption,
      retryEnabled: retryEnabled ?? this.retryEnabled,
      abortSignal: abortSignal ?? this.abortSignal,
      isTerminated: isTerminated,
    );
  }
}
