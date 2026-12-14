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

import 'core/operation_result_impl.dart';

abstract interface class OperationResult<T> {
  abstract final T data;
  abstract final int count;

  factory OperationResult({required T data, required int count}) =
      OperationResultImpl<T>;

  factory OperationResult.fromJson(Map<String, dynamic> json) =
      OperationResultImpl<T>.fromJson;

  Map<String, dynamic> toJson();
}
