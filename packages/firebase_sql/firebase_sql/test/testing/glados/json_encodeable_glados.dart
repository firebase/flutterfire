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

import 'dart:convert';

import 'package:glados/glados.dart';

extension JsonEncodeableAny on Any {
  /// Generates non-null scalar values that can be encoded by [jsonEncode].
  Generator<Object> get jsonEncodeableScalarNotNull =>
      oneOf([this.int, this.double, this.bool, letterOrDigits]);

  /// Generates scalar values that can be encoded by [jsonEncode], including
  /// null.
  Generator<Object?> get jsonEncodeableScalarOrNull =>
      oneOf([this.int, this.double, this.bool, letterOrDigits, null_]);

  /// Generates [Map]s that can be encoded by [jsonEncode].
  ///
  /// The [maxDepth] parameter bounds the total tree depth of the generated
  /// Map, including scalar leaves. For example, a [maxDepth] of 2
  /// generates maps containing only scalar values, while a [maxDepth] of 3
  /// allows nested maps and lists that, themselves must contain only scalars.
  ///
  /// Throws an [ArgumentError] if [maxDepth] is less than 2.
  Generator<Map<String, Object?>> jsonEncodeableMap({int maxDepth = 3}) {
    if (maxDepth <= 1) {
      throw ArgumentError.value(
        maxDepth,
        'maxDepth',
        'maxDepth must be greater than 1',
      );
    }
    return map(letterOrDigits, jsonEncodeableOrNull(maxDepth: maxDepth - 1));
  }

  /// Generates [List]s that can be encoded by [jsonEncode].
  ///
  /// The [maxDepth] parameter bounds the total tree depth of the generated
  /// List, including scalar leaves. For example, a [maxDepth] of 2
  /// generates maps containing only scalar values, while a [maxDepth] of 3
  /// allows nested maps and lists that, themselves must contain only scalars.
  ///
  /// Throws an [ArgumentError] if [maxDepth] is less than 2.
  Generator<List<Object?>> jsonEncodeableList({int maxDepth = 3}) {
    if (maxDepth <= 1) {
      throw ArgumentError.value(
        maxDepth,
        'maxDepth',
        'maxDepth must be greater than 1',
      );
    }
    return list(jsonEncodeableOrNull(maxDepth: maxDepth - 1));
  }

  /// Generates non-null values that can be encoded by [jsonEncode].
  ///
  /// The [maxDepth] parameter bounds the total tree depth of the generated
  /// structure, including scalar leaves. For example, a [maxDepth] of 1
  /// generates only scalars, while a [maxDepth] of 3 allows up to 2 nested
  /// collection levels (e.g. lists inside lists, maps inside lists, lists
  /// inside maps, and maps inside maps containing scalar values).
  ///
  /// Throws an [ArgumentError] if [maxDepth] is less than 1.
  Generator<Object> jsonEncodeableNotNull({int maxDepth = 3}) {
    if (maxDepth == 1) {
      return jsonEncodeableScalarNotNull;
    }
    if (maxDepth < 1) {
      throw ArgumentError.value(
        maxDepth,
        'maxDepth',
        'maxDepth must be at least 1',
      );
    }
    return oneOf([
      jsonEncodeableScalarNotNull,
      jsonEncodeableList(maxDepth: maxDepth),
      jsonEncodeableMap(maxDepth: maxDepth),
    ]);
  }

  /// Generates values that can be encoded by [jsonEncode], including null.
  ///
  /// The [maxDepth] parameter bounds the total tree depth of the generated
  /// structure, including scalar leaves. For example, a [maxDepth] of 1
  /// generates only scalars, while a [maxDepth] of 3 allows up to 2 nested
  /// collection levels (e.g. lists inside lists, maps inside lists, lists
  /// inside maps, and maps inside maps containing scalar values).
  ///
  /// Throws an [ArgumentError] if [maxDepth] is less than 1.
  Generator<Object?> jsonEncodeableOrNull({int maxDepth = 3}) {
    if (maxDepth == 1) {
      return jsonEncodeableScalarOrNull;
    }
    if (maxDepth < 1) {
      throw ArgumentError.value(
        maxDepth,
        'maxDepth',
        'maxDepth must be at least 1',
      );
    }
    return oneOf([
      jsonEncodeableScalarOrNull,
      jsonEncodeableList(maxDepth: maxDepth),
      jsonEncodeableMap(maxDepth: maxDepth),
    ]);
  }
}
