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
import 'package:postgrest/postgrest.dart' as postgrest;

/// Extension on [CountOption] to convert to Postgrest [postgrest.CountOption].
extension CountOptionToPostgrest on CountOption {
  /// Converts this [CountOption] to its corresponding [postgrest.CountOption].
  postgrest.CountOption toPostgrest() => switch (this) {
    CountOption.exact => postgrest.CountOption.exact,
    CountOption.planned => postgrest.CountOption.planned,
    CountOption.estimated => postgrest.CountOption.estimated,
  };
}

/// Extension on [ExplainFormat] to convert to Postgrest [postgrest.ExplainFormat].
extension ExplainFormatToPostgrest on ExplainFormat {
  /// Converts this [ExplainFormat] to its corresponding [postgrest.ExplainFormat].
  postgrest.ExplainFormat toPostgrest() => switch (this) {
    ExplainFormat.text => postgrest.ExplainFormat.text,
    ExplainFormat.json => postgrest.ExplainFormat.json,
  };
}

/// Extension on [TextSearchType] to convert to Postgrest [postgrest.TextSearchType].
extension TextSearchTypeToPostgrest on TextSearchType {
  /// Converts this [TextSearchType] to its corresponding [postgrest.TextSearchType].
  postgrest.TextSearchType toPostgrest() => switch (this) {
    TextSearchType.plain => postgrest.TextSearchType.plain,
    TextSearchType.phrase => postgrest.TextSearchType.phrase,
    TextSearchType.websearch => postgrest.TextSearchType.websearch,
  };
}
