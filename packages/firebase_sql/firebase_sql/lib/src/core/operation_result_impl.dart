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

final class OperationResultImpl<T> implements OperationResult<T> {
  @override
  final T data;

  @override
  final int count;

  const OperationResultImpl({required this.data, required this.count});

  factory OperationResultImpl.fromJson(Map<String, dynamic> json) {
    final countValue = json['count'];
    if (countValue is! num) {
      throw FormatException(
        'Expected count to be a number, got ${countValue.runtimeType}',
        json.toString(),
      );
    }
    return OperationResultImpl<T>(
      data: json['data'] as T,
      count: countValue.toInt(),
    );
  }

  @override
  Map<String, dynamic> toJson() => {'data': data, 'count': count};

  @override
  String toString() => 'OperationResultImpl(data: $data, count: $count)';
}
