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

import 'dart:async' show Completer;

import 'package:firebase_sql/firebase_sql.dart';
import 'package:firebase_sql/src/core/firebase_sql_headers.dart'
    show FirebaseSqlHeaders;
import 'package:glados/glados.dart';
import 'package:tuple_glados/tuple_glados.dart';

import 'anything_glados.dart' show AnythingAny;
import 'json_encodeable_glados.dart' show JsonEncodeableAny;

extension FirebaseSqlBuilderOperationsApplierAny on Any {
  Generator<FirebaseSqlOperationsApplier> firebaseSqlOperationsApplier({
    Iterable<MapEntry<String, String>>? includeHeaders,
  }) => either(
    firebaseSqlRpcApplier(includeHeaders: includeHeaders),
    firebaseSqlFromApplier(includeHeaders: includeHeaders),
  );

  Generator<FirebaseSqlOperationsApplier> firebaseSqlRpcApplier({
    Iterable<MapEntry<String, String>>? includeHeaders,
  }) {
    final includeHeadersList =
        includeHeaders?.toList() ?? const <MapEntry<String, String>>[];
    final excludedHeaderKeysLowercase = includeHeadersList
        .map((e) => e.key.trim().toLowerCase())
        .toSet();
    final baseGenerator = any.combine3(
      either(null_, map(letters, letters)),
      firebaseSqlRpcOperation,
      _firebaseSqlFilterBuilderStagedApplier(
        excludedHeaderKeysLowercase: excludedHeaderKeysLowercase,
        canMaxAffected: true,
      ),
      (headers, rpcOperation, filterBuilderStagedApplier) => (
        headers: _filterHeaders(headers, excludedHeaderKeysLowercase),
        rpcOperation: rpcOperation,
        filterBuilderStagedApplier: filterBuilderStagedApplier,
      ),
    );

    if (includeHeadersList.isEmpty) {
      return baseGenerator.map((t) {
        final filterApplier = t.filterBuilderStagedApplier.build();
        final operations = List.unmodifiable([
          t.rpcOperation,
          ...filterApplier.operations,
        ]);
        final apply = (firebaseSql) {
          FirebaseSqlFilterBuilder filterBuilder = t.rpcOperation.apply(
            firebaseSql,
          );
          return filterApplier.apply(filterBuilder);
        };
        return (headers: t.headers, operations: operations, apply: apply);
      });
    }

    return any.combine2(baseGenerator, any.int, (t, seed) {
      final assignedHeaders = _assignIncludeHeaders(
        initialHeaders: t.headers,
        stages: t.filterBuilderStagedApplier.selfTypeStages,
        includeHeadersList: includeHeadersList,
        random: Random(seed),
      );
      final filterApplier = t.filterBuilderStagedApplier.build();
      final operations = List.unmodifiable([
        t.rpcOperation,
        ...filterApplier.operations,
      ]);
      final apply = (firebaseSql) {
        FirebaseSqlFilterBuilder filterBuilder = t.rpcOperation.apply(
          firebaseSql,
        );
        return filterApplier.apply(filterBuilder);
      };
      return (headers: assignedHeaders, operations: operations, apply: apply);
    });
  }

  Generator<FirebaseSqlOperationsApplier> firebaseSqlFromApplier({
    Iterable<MapEntry<String, String>>? includeHeaders,
  }) {
    final includeHeadersList =
        includeHeaders?.toList() ?? const <MapEntry<String, String>>[];
    final excludedHeaderKeysLowercase = includeHeadersList
        .map((e) => e.key.trim().toLowerCase())
        .toSet();
    final baseGenerator = any.combine3(
      either(null_, map(letters, letters)),
      firebaseSqlFromOperation,
      _firebaseSqlQueryBuilderStagedApplier(
        excludedHeaderKeysLowercase: excludedHeaderKeysLowercase,
      ),
      (headers, fromOperation, queryBuilderStagedApplier) => (
        headers: _filterHeaders(headers, excludedHeaderKeysLowercase),
        fromOperation: fromOperation,
        queryBuilderStagedApplier: queryBuilderStagedApplier,
      ),
    );

    if (includeHeadersList.isEmpty) {
      return baseGenerator.map((t) {
        final queryApplier = t.queryBuilderStagedApplier.build();
        final operations = List.unmodifiable([
          t.fromOperation,
          ...queryApplier.operations,
        ]);
        final apply = (firebaseSql) {
          FirebaseSqlQueryBuilder queryBuilder = t.fromOperation.apply(
            firebaseSql,
          );
          return queryApplier.apply(queryBuilder);
        };
        return (headers: t.headers, operations: operations, apply: apply);
      });
    }

    return any.combine2(baseGenerator, any.int, (t, seed) {
      final assignedHeaders = _assignIncludeHeaders(
        initialHeaders: t.headers,
        stages: t.queryBuilderStagedApplier.selfTypeStages,
        includeHeadersList: includeHeadersList,
        random: Random(seed),
      );
      final queryApplier = t.queryBuilderStagedApplier.build();
      final operations = List.unmodifiable([
        t.fromOperation,
        ...queryApplier.operations,
      ]);
      final apply = (firebaseSql) {
        FirebaseSqlQueryBuilder queryBuilder = t.fromOperation.apply(
          firebaseSql,
        );
        return queryApplier.apply(queryBuilder);
      };
      return (headers: assignedHeaders, operations: operations, apply: apply);
    });
  }

  static Map<String, String>? _assignIncludeHeaders({
    required Map<String, String>? initialHeaders,
    required List<_SelfTypeOperationStage> stages,
    required List<MapEntry<String, String>> includeHeadersList,
    required Random random,
  }) {
    var totalBuilderOps = stages.fold<int>(
      0,
      (sum, stage) => sum + stage.length(),
    );
    while (1 + totalBuilderOps < includeHeadersList.length) {
      final stage = stages[random.nextInt(stages.length)];
      stage.appendSetHeader('', '');
      totalBuilderOps++;
    }

    final totalSlots = 1 + totalBuilderOps;
    final allSlotIndices = List<int>.generate(totalSlots, (i) => i)
      ..shuffle(random);
    final chosenSlotIndices = allSlotIndices.sublist(
      0,
      includeHeadersList.length,
    )..sort();

    var headers = initialHeaders;
    for (var j = 0; j < includeHeadersList.length; j++) {
      final entry = includeHeadersList[j];
      final slotIndex = chosenSlotIndices[j];
      if (slotIndex == 0) {
        final entries = <MapEntry<String, String>>[
          if (headers != null) ...headers.entries,
          entry,
        ]..shuffle(random);
        headers = Map<String, String>.fromEntries(entries);
      } else {
        var remaining = slotIndex - 1;
        for (final stage in stages) {
          final len = stage.length();
          if (remaining < len) {
            stage.replaceWithSetHeader(remaining, entry.key, entry.value);
            break;
          }
          remaining -= len;
        }
      }
    }

    return headers;
  }

  Generator<FirebaseSqlFilterBuilderOperationsApplier>
  get firebaseSqlFilterBuilderOperationsApplier =>
      _firebaseSqlFilterBuilderStagedApplier().map((s) => s.build());

  Generator<_FilterBuilderStagedApplier>
  _firebaseSqlFilterBuilderStagedApplier({
    Set<String> excludedHeaderKeysLowercase = const {},
    bool isHeadRequest = false,
    bool canMaxAffected = false,
  }) =>
      tuple2(
        listWithLengthInRange(0, 5, firebaseSqlFilterBuilderOperation),
        _firebaseSqlTransformBuilderStagedApplier(
          excludedHeaderKeysLowercase: excludedHeaderKeysLowercase,
          isHeadRequest: isHeadRequest,
          canMaxAffected: canMaxAffected,
        ),
      ).map((t) {
        final transformStaged = t.item2;
        final filterBuilderOperations = t.item1
            .where(
              (op) =>
                  !transformStaged.isCsv ||
                  op is! FirebaseSqlFilterBuilderStripNullsOperation,
            )
            .map(
              (op) => _sanitizeFilterBuilderOperation(
                op,
                excludedHeaderKeysLowercase,
              ),
            )
            .toList();

        final selfTypeStages = <_SelfTypeOperationStage>[
          _stageFor<FirebaseSqlFilterBuilderOperation>(
            filterBuilderOperations,
            (k, v) =>
                FirebaseSqlFilterBuilderSetHeaderOperation(key: k, value: v),
          ),
          ...transformStaged.selfTypeStages,
        ];

        return (
          selfTypeStages: selfTypeStages,
          build: () {
            final transformApplier = transformStaged.build();
            final operations = List.unmodifiable([
              ...filterBuilderOperations,
              ...transformApplier.operations,
            ]);

            final apply = (firebaseSqlFilterBuilder) {
              var filterBuilder = firebaseSqlFilterBuilder;
              for (final filterBuilderOperation in filterBuilderOperations) {
                filterBuilder = filterBuilderOperation.apply(filterBuilder);
              }

              return transformApplier.apply(filterBuilder);
            };

            return (operations: operations, apply: apply);
          },
        );
      });

  Generator<_TransformBuilderStagedApplier>
  _firebaseSqlTransformBuilderStagedApplier({
    Set<String> excludedHeaderKeysLowercase = const {},
    bool isHeadRequest = false,
    bool canMaxAffected = false,
  }) =>
      tuple3(
        listWithLengthInRange(
          0,
          3,
          canMaxAffected
              ? firebaseSqlTransformBuilderSelfTypeOperationWithMaxAffected
              : firebaseSqlTransformBuilderSelfTypeOperation,
        ),
        either(
          null_,
          isHeadRequest
              ? always<
                  FirebaseSqlTransformBuilderOperation<FirebaseSqlBuilder>
                >(const FirebaseSqlTransformBuilderHeadOperation())
              : firebaseSqlTransformBuilderBuilderTypeOperation,
        ),
        listWithLengthInRange(0, 3, firebaseSqlBuilderOperation),
      ).map((t) {
        final terminalOp = t.item2;
        final isCsv = terminalOp is FirebaseSqlTransformBuilderCsvOperation;
        final transformBuilderSelfTypeOperations = t.item1
            .where(
              (op) =>
                  (!isHeadRequest ||
                      op is! FirebaseSqlTransformBuilderSelectOperation) &&
                  (!isCsv ||
                      op is! FirebaseSqlTransformBuilderStripNullsOperation),
            )
            .map(
              (op) => _sanitizeTransformBuilderSelfTypeOperation(
                op,
                excludedHeaderKeysLowercase,
              ),
            )
            .toList();
        final builderOperations = t.item3
            .where(
              (op) => !isCsv || op is! FirebaseSqlBuilderStripNullsOperation,
            )
            .map(
              (op) =>
                  _sanitizeBuilderOperation(op, excludedHeaderKeysLowercase),
            )
            .toList();

        final selfTypeStages = <_SelfTypeOperationStage>[
          _stageFor<
            FirebaseSqlTransformBuilderOperation<FirebaseSqlTransformBuilder>
          >(
            transformBuilderSelfTypeOperations,
            (k, v) =>
                FirebaseSqlTransformBuilderSetHeaderOperation(key: k, value: v),
          ),
          _stageFor<FirebaseSqlBuilderOperation>(
            builderOperations,
            (k, v) => FirebaseSqlBuilderSetHeaderOperation(key: k, value: v),
          ),
        ];

        return (
          isCsv: isCsv,
          selfTypeStages: selfTypeStages,
          build: () {
            final operations = List.unmodifiable([
              ...transformBuilderSelfTypeOperations,
              ?terminalOp,
              ...builderOperations,
            ]);

            final apply = (FirebaseSqlTransformBuilder transformBuilder) {
              var currentTransform = transformBuilder;
              for (final op in transformBuilderSelfTypeOperations) {
                currentTransform = op.apply(currentTransform);
              }

              FirebaseSqlBuilder builder = terminalOp != null
                  ? terminalOp.apply(currentTransform)
                  : currentTransform;

              for (final builderOperation in builderOperations) {
                builder = builderOperation.apply(builder);
              }

              return builder;
            };

            return (operations: operations, apply: apply);
          },
        );
      });

  static Map<String, String>? _filterHeaders(
    Map<String, String>? headers,
    Set<String> excludedHeaderKeysLowercase,
  ) {
    if (headers == null) {
      return null;
    }
    return {
      for (final entry in headers.entries)
        if (!FirebaseSqlHeaders.contains(entry.key) &&
            !excludedHeaderKeysLowercase.contains(
              entry.key.trim().toLowerCase(),
            ))
          entry.key: entry.value,
    };
  }

  static String _nonCollidingHeaderKey(
    String key,
    Set<String> excludedHeaderKeysLowercase,
  ) {
    final buffer = StringBuffer(key);
    while (FirebaseSqlHeaders.contains(buffer.toString()) ||
        excludedHeaderKeysLowercase.contains(
          buffer.toString().trim().toLowerCase(),
        )) {
      buffer.write('a');
    }
    return buffer.toString();
  }

  static FirebaseSqlFilterBuilderOperation _sanitizeFilterBuilderOperation(
    FirebaseSqlFilterBuilderOperation op,
    Set<String> excludedHeaderKeysLowercase,
  ) {
    if (op is FirebaseSqlFilterBuilderSetHeaderOperation &&
        (FirebaseSqlHeaders.contains(op.key) ||
            excludedHeaderKeysLowercase.contains(
              op.key.trim().toLowerCase(),
            ))) {
      return FirebaseSqlFilterBuilderSetHeaderOperation(
        key: _nonCollidingHeaderKey(op.key, excludedHeaderKeysLowercase),
        value: op.value,
      );
    }
    return op;
  }

  static FirebaseSqlTransformBuilderOperation<FirebaseSqlTransformBuilder>
  _sanitizeTransformBuilderSelfTypeOperation(
    FirebaseSqlTransformBuilderOperation<FirebaseSqlTransformBuilder> op,
    Set<String> excludedHeaderKeysLowercase,
  ) {
    if (op is FirebaseSqlTransformBuilderSetHeaderOperation &&
        (FirebaseSqlHeaders.contains(op.key) ||
            excludedHeaderKeysLowercase.contains(
              op.key.trim().toLowerCase(),
            ))) {
      return FirebaseSqlTransformBuilderSetHeaderOperation(
        key: _nonCollidingHeaderKey(op.key, excludedHeaderKeysLowercase),
        value: op.value,
      );
    }
    return op;
  }

  static FirebaseSqlBuilderOperation _sanitizeBuilderOperation(
    FirebaseSqlBuilderOperation op,
    Set<String> excludedHeaderKeysLowercase,
  ) {
    if (op is FirebaseSqlBuilderSetHeaderOperation &&
        (FirebaseSqlHeaders.contains(op.key) ||
            excludedHeaderKeysLowercase.contains(
              op.key.trim().toLowerCase(),
            ))) {
      return FirebaseSqlBuilderSetHeaderOperation(
        key: _nonCollidingHeaderKey(op.key, excludedHeaderKeysLowercase),
        value: op.value,
      );
    }
    return op;
  }

  Generator<FirebaseSqlQueryBuilderOperationsApplier>
  get firebaseSqlQueryBuilderOperationsApplier =>
      _firebaseSqlQueryBuilderStagedApplier().map((s) => s.build());

  Generator<_QueryBuilderStagedApplier> _firebaseSqlQueryBuilderStagedApplier({
    Set<String> excludedHeaderKeysLowercase = const {},
  }) => oneOf([
    // Filter-returning verbs: select, update, delete, count
    firebaseSqlQueryBuilderFilterTypeOperation.bind((verbOp) {
      final isHead = verbOp is FirebaseSqlQueryBuilderCountOperation;
      final canMaxAffected =
          verbOp is FirebaseSqlQueryBuilderUpdateOperation ||
          verbOp is FirebaseSqlQueryBuilderDeleteOperation;
      return _firebaseSqlFilterBuilderStagedApplier(
        excludedHeaderKeysLowercase: excludedHeaderKeysLowercase,
        isHeadRequest: isHead,
        canMaxAffected: canMaxAffected,
      ).map(
        (filterStaged) => (
          selfTypeStages: filterStaged.selfTypeStages,
          build: () {
            final filterApplier = filterStaged.build();
            final operations = List.unmodifiable([
              verbOp,
              ...filterApplier.operations,
            ]);
            final apply = (FirebaseSqlQueryBuilder qb) =>
                filterApplier.apply(verbOp.apply(qb));
            return (operations: operations, apply: apply);
          },
        ),
      );
    }),
    // Transform-returning verbs: insert, upsert
    firebaseSqlQueryBuilderTransformTypeOperation.bind(
      (verbOp) =>
          _firebaseSqlTransformBuilderStagedApplier(
            excludedHeaderKeysLowercase: excludedHeaderKeysLowercase,
          ).map(
            (transformStaged) => (
              selfTypeStages: transformStaged.selfTypeStages,
              build: () {
                final transformApplier = transformStaged.build();
                final operations = List.unmodifiable([
                  verbOp,
                  ...transformApplier.operations,
                ]);
                final apply = (FirebaseSqlQueryBuilder qb) =>
                    transformApplier.apply(verbOp.apply(qb));
                return (operations: operations, apply: apply);
              },
            ),
          ),
    ),
  ]);

  Generator<FirebaseSqlTransformBuilderToBuilderOperationsApplier>
  get firebaseSqlTransformBuilderToBuilderOperationsApplier =>
      _firebaseSqlTransformBuilderStagedApplier().map((s) => s.build());
}

final class _SelfTypeOperationStage {
  final int Function() length;
  final void Function(int index, String key, String value) replaceWithSetHeader;
  final void Function(String key, String value) appendSetHeader;

  const _SelfTypeOperationStage({
    required this.length,
    required this.replaceWithSetHeader,
    required this.appendSetHeader,
  });
}

_SelfTypeOperationStage _stageFor<OpType>(
  List<OpType> operations,
  OpType Function(String key, String value) createSetHeader,
) => _SelfTypeOperationStage(
  length: () => operations.length,
  replaceWithSetHeader: (index, key, value) {
    operations[index] = createSetHeader(key, value);
  },
  appendSetHeader: (key, value) {
    operations.add(createSetHeader(key, value));
  },
);

typedef _FilterBuilderStagedApplier = ({
  List<_SelfTypeOperationStage> selfTypeStages,
  FirebaseSqlFilterBuilderOperationsApplier Function() build,
});

typedef _TransformBuilderStagedApplier = ({
  bool isCsv,
  List<_SelfTypeOperationStage> selfTypeStages,
  FirebaseSqlTransformBuilderToBuilderOperationsApplier Function() build,
});

typedef _QueryBuilderStagedApplier = ({
  List<_SelfTypeOperationStage> selfTypeStages,
  FirebaseSqlQueryBuilderOperationsApplier Function() build,
});

typedef FirebaseSqlOperationsApplier = ({
  Map<String, String>? headers,
  List<dynamic> operations,
  FirebaseSqlBuilder Function(FirebaseSql) apply,
});

typedef FirebaseSqlFilterBuilderOperationsApplier = ({
  List<dynamic> operations,
  FirebaseSqlBuilder Function(FirebaseSqlFilterBuilder) apply,
});

typedef FirebaseSqlTransformBuilderToBuilderOperationsApplier = ({
  List<dynamic> operations,
  FirebaseSqlBuilder Function(FirebaseSqlTransformBuilder) apply,
});

typedef FirebaseSqlQueryBuilderOperationsApplier = ({
  List<dynamic> operations,
  FirebaseSqlBuilder Function(FirebaseSqlQueryBuilder) apply,
});

T _identityConverter<T>(T value) => value;

extension FirebaseSqlOperationAny on Any {
  Generator<FirebaseSqlFromOperation> get firebaseSqlFromOperation => any
      .nonEmptyLetters
      .map((table) => FirebaseSqlFromOperation(table: table));

  Generator<FirebaseSqlRpcOperation> get firebaseSqlRpcOperation =>
      oneOf([firebaseSqlRpcGetOperation, firebaseSqlRpcPostOperation]);

  Generator<FirebaseSqlRpcOperation> get firebaseSqlRpcGetOperation =>
      any.combine2(
        any.nonEmptyLetters,
        jsonEncodeableMap(),
        (fn, params) =>
            FirebaseSqlRpcOperation(fn: fn, params: params, get: true),
      );

  Generator<FirebaseSqlRpcOperation> get firebaseSqlRpcPostOperation =>
      any.combine2(
        any.nonEmptyLetters,
        any.either(null_, jsonEncodeableMap()),
        (fn, params) =>
            FirebaseSqlRpcOperation(fn: fn, params: params, get: false),
      );

  Generator<FirebaseSqlOperation> get firebaseSqlOperation =>
      either(firebaseSqlFromOperation, firebaseSqlRpcOperation);
}

sealed class FirebaseSqlOperation<T> {
  const FirebaseSqlOperation();

  T apply(FirebaseSql firebaseSql);
}

final class FirebaseSqlFromOperation
    extends FirebaseSqlOperation<FirebaseSqlQueryBuilder> {
  final String table;

  const FirebaseSqlFromOperation({required this.table});

  @override
  FirebaseSqlQueryBuilder apply(FirebaseSql firebaseSql) =>
      firebaseSql.from(table);

  @override
  String toString() => 'FirebaseSqlFromOperation(table=$table)';
}

final class FirebaseSqlRpcOperation
    extends FirebaseSqlOperation<FirebaseSqlFilterBuilder<dynamic>> {
  final String fn;
  final Map<String, dynamic>? params;
  final bool get;

  const FirebaseSqlRpcOperation({
    required this.fn,
    required this.params,
    required this.get,
  });

  @override
  FirebaseSqlFilterBuilder<dynamic> apply(FirebaseSql firebaseSql) =>
      firebaseSql.rpc(fn, params: params, get: get);

  @override
  String toString() =>
      'FirebaseSqlRpcOperation(fn=$fn, params=$params, get=$get)';
}

extension FirebaseSqlFilterBuilderAny on Any {
  Generator<FirebaseSqlFilterBuilderNotOperation>
  get firebaseSqlFilterBuilderNotOperation => any.combine3(
    any.letters,
    any.letters,
    any.jsonEncodeableOrNull(),
    (column, operator, value) => FirebaseSqlFilterBuilderNotOperation(
      column: column,
      operator: operator,
      value: value,
    ),
  );

  Generator<FirebaseSqlFilterBuilderOrOperation>
  get firebaseSqlFilterBuilderOrOperation => any.combine2(
    any.letters,
    any.either(null_, any.letters),
    (filters, referencedTable) => FirebaseSqlFilterBuilderOrOperation(
      filters: filters,
      referencedTable: referencedTable,
    ),
  );

  Generator<FirebaseSqlFilterBuilderEqOperation>
  get firebaseSqlFilterBuilderEqOperation => any.combine2(
    any.letters,
    any.jsonEncodeableNotNull(),
    (column, value) =>
        FirebaseSqlFilterBuilderEqOperation(column: column, value: value),
  );

  Generator<FirebaseSqlFilterBuilderNeqOperation>
  get firebaseSqlFilterBuilderNeqOperation => any.combine2(
    any.letters,
    any.jsonEncodeableNotNull(),
    (column, value) =>
        FirebaseSqlFilterBuilderNeqOperation(column: column, value: value),
  );

  Generator<FirebaseSqlFilterBuilderGtOperation>
  get firebaseSqlFilterBuilderGtOperation => any.combine2(
    any.letters,
    any.jsonEncodeableNotNull(),
    (column, value) =>
        FirebaseSqlFilterBuilderGtOperation(column: column, value: value),
  );

  Generator<FirebaseSqlFilterBuilderGteOperation>
  get firebaseSqlFilterBuilderGteOperation => any.combine2(
    any.letters,
    any.jsonEncodeableNotNull(),
    (column, value) =>
        FirebaseSqlFilterBuilderGteOperation(column: column, value: value),
  );

  Generator<FirebaseSqlFilterBuilderLtOperation>
  get firebaseSqlFilterBuilderLtOperation => any.combine2(
    any.letters,
    any.jsonEncodeableNotNull(),
    (column, value) =>
        FirebaseSqlFilterBuilderLtOperation(column: column, value: value),
  );

  Generator<FirebaseSqlFilterBuilderLteOperation>
  get firebaseSqlFilterBuilderLteOperation => any.combine2(
    any.letters,
    any.jsonEncodeableNotNull(),
    (column, value) =>
        FirebaseSqlFilterBuilderLteOperation(column: column, value: value),
  );

  Generator<FirebaseSqlFilterBuilderLikeOperation>
  get firebaseSqlFilterBuilderLikeOperation => any.combine2(
    any.letters,
    any.letters,
    (column, pattern) =>
        FirebaseSqlFilterBuilderLikeOperation(column: column, pattern: pattern),
  );

  Generator<FirebaseSqlFilterBuilderIlikeOperation>
  get firebaseSqlFilterBuilderIlikeOperation => any.combine2(
    any.letters,
    any.letters,
    (column, pattern) => FirebaseSqlFilterBuilderIlikeOperation(
      column: column,
      pattern: pattern,
    ),
  );

  Generator<FirebaseSqlFilterBuilderRangeLtOperation>
  get firebaseSqlFilterBuilderRangeLtOperation => any.combine2(
    any.letters,
    any.letters,
    (column, range) =>
        FirebaseSqlFilterBuilderRangeLtOperation(column: column, range: range),
  );

  Generator<FirebaseSqlFilterBuilderRangeGtOperation>
  get firebaseSqlFilterBuilderRangeGtOperation => any.combine2(
    any.letters,
    any.letters,
    (column, range) =>
        FirebaseSqlFilterBuilderRangeGtOperation(column: column, range: range),
  );

  Generator<FirebaseSqlFilterBuilderRangeGteOperation>
  get firebaseSqlFilterBuilderRangeGteOperation => any.combine2(
    any.letters,
    any.letters,
    (column, range) =>
        FirebaseSqlFilterBuilderRangeGteOperation(column: column, range: range),
  );

  Generator<FirebaseSqlFilterBuilderRangeLteOperation>
  get firebaseSqlFilterBuilderRangeLteOperation => any.combine2(
    any.letters,
    any.letters,
    (column, range) =>
        FirebaseSqlFilterBuilderRangeLteOperation(column: column, range: range),
  );

  Generator<FirebaseSqlFilterBuilderRangeAdjacentOperation>
  get firebaseSqlFilterBuilderRangeAdjacentOperation => any.combine2(
    any.letters,
    any.letters,
    (column, range) => FirebaseSqlFilterBuilderRangeAdjacentOperation(
      column: column,
      range: range,
    ),
  );

  Generator<FirebaseSqlFilterBuilderFilterOperation>
  get firebaseSqlFilterBuilderFilterOperation => any.combine3(
    any.letters,
    any.letters,
    any.jsonEncodeableOrNull(),
    (column, operator, value) => FirebaseSqlFilterBuilderFilterOperation(
      column: column,
      operator: operator,
      value: value,
    ),
  );

  Generator<FirebaseSqlFilterBuilderMatchRegexOperation>
  get firebaseSqlFilterBuilderMatchRegexOperation => any.combine2(
    any.letters,
    any.letters,
    (column, pattern) => FirebaseSqlFilterBuilderMatchRegexOperation(
      column: column,
      pattern: pattern,
    ),
  );

  Generator<FirebaseSqlFilterBuilderImatchRegexOperation>
  get firebaseSqlFilterBuilderImatchRegexOperation => any.combine2(
    any.letters,
    any.letters,
    (column, pattern) => FirebaseSqlFilterBuilderImatchRegexOperation(
      column: column,
      pattern: pattern,
    ),
  );

  Generator<FirebaseSqlFilterBuilderLikeAllOfOperation>
  get firebaseSqlFilterBuilderLikeAllOfOperation => any.combine2(
    any.letters,
    any.list(any.letters),
    (column, patterns) => FirebaseSqlFilterBuilderLikeAllOfOperation(
      column: column,
      patterns: patterns,
    ),
  );

  Generator<FirebaseSqlFilterBuilderLikeAnyOfOperation>
  get firebaseSqlFilterBuilderLikeAnyOfOperation => any.combine2(
    any.letters,
    any.list(any.letters),
    (column, patterns) => FirebaseSqlFilterBuilderLikeAnyOfOperation(
      column: column,
      patterns: patterns,
    ),
  );

  Generator<FirebaseSqlFilterBuilderIlikeAllOfOperation>
  get firebaseSqlFilterBuilderIlikeAllOfOperation => any.combine2(
    any.letters,
    any.list(any.letters),
    (column, patterns) => FirebaseSqlFilterBuilderIlikeAllOfOperation(
      column: column,
      patterns: patterns,
    ),
  );

  Generator<FirebaseSqlFilterBuilderIlikeAnyOfOperation>
  get firebaseSqlFilterBuilderIlikeAnyOfOperation => any.combine2(
    any.letters,
    any.list(any.letters),
    (column, patterns) => FirebaseSqlFilterBuilderIlikeAnyOfOperation(
      column: column,
      patterns: patterns,
    ),
  );

  Generator<FirebaseSqlFilterBuilderIsFilterOperation>
  get firebaseSqlFilterBuilderIsFilterOperation => any.combine2(
    any.letters,
    any.either(null_, any.bool),
    (column, value) =>
        FirebaseSqlFilterBuilderIsFilterOperation(column: column, value: value),
  );

  Generator<FirebaseSqlFilterBuilderInFilterOperation>
  get firebaseSqlFilterBuilderInFilterOperation => any.combine2(
    any.letters,
    any.list(any.jsonEncodeableOrNull()),
    (column, values) => FirebaseSqlFilterBuilderInFilterOperation(
      column: column,
      values: values,
    ),
  );

  Generator<FirebaseSqlFilterBuilderNotInFilterOperation>
  get firebaseSqlFilterBuilderNotInFilterOperation => any.combine2(
    any.letters,
    any.list(any.jsonEncodeableOrNull()),
    (column, values) => FirebaseSqlFilterBuilderNotInFilterOperation(
      column: column,
      values: values,
    ),
  );

  Generator<FirebaseSqlFilterBuilderContainsOperation>
  get firebaseSqlFilterBuilderContainsOperation => any.combine2(
    any.letters,
    any.jsonEncodeableNotNull(),
    (column, value) =>
        FirebaseSqlFilterBuilderContainsOperation(column: column, value: value),
  );

  Generator<FirebaseSqlFilterBuilderContainedByOperation>
  get firebaseSqlFilterBuilderContainedByOperation => any.combine2(
    any.letters,
    any.jsonEncodeableNotNull(),
    (column, value) => FirebaseSqlFilterBuilderContainedByOperation(
      column: column,
      value: value,
    ),
  );

  Generator<FirebaseSqlFilterBuilderOverlapsOperation>
  get firebaseSqlFilterBuilderOverlapsOperation => any.combine2(
    any.letters,
    any.jsonEncodeableNotNull(),
    (column, value) =>
        FirebaseSqlFilterBuilderOverlapsOperation(column: column, value: value),
  );

  Generator<FirebaseSqlFilterBuilderTextSearchOperation>
  get firebaseSqlFilterBuilderTextSearchOperation => any.combine4(
    any.letters,
    any.letters,
    any.either(null_, any.letters),
    any.either(null_, any.choose(TextSearchType.values)),
    (column, query, config, type) =>
        FirebaseSqlFilterBuilderTextSearchOperation(
          column: column,
          query: query,
          config: config,
          type: type,
        ),
  );

  Generator<FirebaseSqlFilterBuilderMatchOperation>
  get firebaseSqlFilterBuilderMatchOperation => any
      .map(any.letters, any.anythingNotNull)
      .map((query) => FirebaseSqlFilterBuilderMatchOperation(query: query));

  Generator<FirebaseSqlFilterBuilderIsDistinctOperation>
  get firebaseSqlFilterBuilderIsDistinctOperation => any.combine2(
    any.letters,
    any.jsonEncodeableOrNull(),
    (column, value) => FirebaseSqlFilterBuilderIsDistinctOperation(
      column: column,
      value: value,
    ),
  );

  Generator<FirebaseSqlFilterBuilderRetryOperation>
  get firebaseSqlFilterBuilderRetryOperation => any.bool.map(
    (enabled) => FirebaseSqlFilterBuilderRetryOperation(enabled: enabled),
  );

  Generator<FirebaseSqlFilterBuilderSetHeaderOperation>
  get firebaseSqlFilterBuilderSetHeaderOperation => any.combine2(
    any.letters,
    any.letters,
    (key, value) =>
        FirebaseSqlFilterBuilderSetHeaderOperation(key: key, value: value),
  );

  Generator<FirebaseSqlFilterBuilderAbortSignalOperation>
  get firebaseSqlFilterBuilderAbortSignalOperation => any.simple(
    generate: (random, size) => FirebaseSqlFilterBuilderAbortSignalOperation(
      abortSignal: Completer<void>().future,
    ),
    shrink: (input) => [],
  );

  Generator<FirebaseSqlFilterBuilderStripNullsOperation>
  get firebaseSqlFilterBuilderStripNullsOperation =>
      always(const FirebaseSqlFilterBuilderStripNullsOperation());

  Generator<FirebaseSqlFilterBuilderOperation>
  get firebaseSqlFilterBuilderOperation => oneOf([
    firebaseSqlFilterBuilderNotOperation,
    firebaseSqlFilterBuilderOrOperation,
    firebaseSqlFilterBuilderEqOperation,
    firebaseSqlFilterBuilderNeqOperation,
    firebaseSqlFilterBuilderGtOperation,
    firebaseSqlFilterBuilderGteOperation,
    firebaseSqlFilterBuilderLtOperation,
    firebaseSqlFilterBuilderLteOperation,
    firebaseSqlFilterBuilderLikeOperation,
    firebaseSqlFilterBuilderIlikeOperation,
    firebaseSqlFilterBuilderRangeLtOperation,
    firebaseSqlFilterBuilderRangeGtOperation,
    firebaseSqlFilterBuilderRangeGteOperation,
    firebaseSqlFilterBuilderRangeLteOperation,
    firebaseSqlFilterBuilderRangeAdjacentOperation,
    firebaseSqlFilterBuilderFilterOperation,
    firebaseSqlFilterBuilderMatchRegexOperation,
    firebaseSqlFilterBuilderImatchRegexOperation,
    firebaseSqlFilterBuilderLikeAllOfOperation,
    firebaseSqlFilterBuilderLikeAnyOfOperation,
    firebaseSqlFilterBuilderIlikeAllOfOperation,
    firebaseSqlFilterBuilderIlikeAnyOfOperation,
    firebaseSqlFilterBuilderIsFilterOperation,
    firebaseSqlFilterBuilderInFilterOperation,
    firebaseSqlFilterBuilderNotInFilterOperation,
    firebaseSqlFilterBuilderContainsOperation,
    firebaseSqlFilterBuilderContainedByOperation,
    firebaseSqlFilterBuilderOverlapsOperation,
    firebaseSqlFilterBuilderTextSearchOperation,
    firebaseSqlFilterBuilderMatchOperation,
    firebaseSqlFilterBuilderIsDistinctOperation,
    firebaseSqlFilterBuilderRetryOperation,
    firebaseSqlFilterBuilderSetHeaderOperation,
    firebaseSqlFilterBuilderAbortSignalOperation,
    firebaseSqlFilterBuilderStripNullsOperation,
  ]);
}

sealed class FirebaseSqlFilterBuilderOperation {
  const FirebaseSqlFilterBuilderOperation();

  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  );
}

final class FirebaseSqlFilterBuilderNotOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final String operator;
  final Object? value;

  const FirebaseSqlFilterBuilderNotOperation({
    required this.column,
    required this.operator,
    required this.value,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.not(column, operator, value);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderNotOperation(column=$column, operator=$operator, value=$value)';
}

final class FirebaseSqlFilterBuilderOrOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String filters;
  final String? referencedTable;

  const FirebaseSqlFilterBuilderOrOperation({
    required this.filters,
    this.referencedTable,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.or(filters, referencedTable: referencedTable);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderOrOperation(filters=$filters, referencedTable=$referencedTable)';
}

final class FirebaseSqlFilterBuilderEqOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final Object value;

  const FirebaseSqlFilterBuilderEqOperation({
    required this.column,
    required this.value,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.eq(column, value);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderEqOperation(column=$column, value=$value)';
}

final class FirebaseSqlFilterBuilderNeqOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final Object value;

  const FirebaseSqlFilterBuilderNeqOperation({
    required this.column,
    required this.value,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.neq(column, value);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderNeqOperation(column=$column, value=$value)';
}

final class FirebaseSqlFilterBuilderGtOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final Object value;

  const FirebaseSqlFilterBuilderGtOperation({
    required this.column,
    required this.value,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.gt(column, value);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderGtOperation(column=$column, value=$value)';
}

final class FirebaseSqlFilterBuilderGteOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final Object value;

  const FirebaseSqlFilterBuilderGteOperation({
    required this.column,
    required this.value,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.gte(column, value);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderGteOperation(column=$column, value=$value)';
}

final class FirebaseSqlFilterBuilderLtOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final Object value;

  const FirebaseSqlFilterBuilderLtOperation({
    required this.column,
    required this.value,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.lt(column, value);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderLtOperation(column=$column, value=$value)';
}

final class FirebaseSqlFilterBuilderLteOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final Object value;

  const FirebaseSqlFilterBuilderLteOperation({
    required this.column,
    required this.value,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.lte(column, value);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderLteOperation(column=$column, value=$value)';
}

final class FirebaseSqlFilterBuilderLikeOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final String pattern;

  const FirebaseSqlFilterBuilderLikeOperation({
    required this.column,
    required this.pattern,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.like(column, pattern);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderLikeOperation(column=$column, pattern=$pattern)';
}

final class FirebaseSqlFilterBuilderIlikeOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final String pattern;

  const FirebaseSqlFilterBuilderIlikeOperation({
    required this.column,
    required this.pattern,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.ilike(column, pattern);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderIlikeOperation(column=$column, pattern=$pattern)';
}

final class FirebaseSqlFilterBuilderRangeLtOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final String range;

  const FirebaseSqlFilterBuilderRangeLtOperation({
    required this.column,
    required this.range,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.rangeLt(column, range);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderRangeLtOperation(column=$column, range=$range)';
}

final class FirebaseSqlFilterBuilderRangeGtOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final String range;

  const FirebaseSqlFilterBuilderRangeGtOperation({
    required this.column,
    required this.range,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.rangeGt(column, range);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderRangeGtOperation(column=$column, range=$range)';
}

final class FirebaseSqlFilterBuilderRangeGteOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final String range;

  const FirebaseSqlFilterBuilderRangeGteOperation({
    required this.column,
    required this.range,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.rangeGte(column, range);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderRangeGteOperation(column=$column, range=$range)';
}

final class FirebaseSqlFilterBuilderRangeLteOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final String range;

  const FirebaseSqlFilterBuilderRangeLteOperation({
    required this.column,
    required this.range,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.rangeLte(column, range);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderRangeLteOperation(column=$column, range=$range)';
}

final class FirebaseSqlFilterBuilderRangeAdjacentOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final String range;

  const FirebaseSqlFilterBuilderRangeAdjacentOperation({
    required this.column,
    required this.range,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.rangeAdjacent(column, range);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderRangeAdjacentOperation(column=$column, range=$range)';
}

final class FirebaseSqlFilterBuilderFilterOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final String operator;
  final Object? value;

  const FirebaseSqlFilterBuilderFilterOperation({
    required this.column,
    required this.operator,
    required this.value,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.filter(column, operator, value);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderFilterOperation(column=$column, operator=$operator, value=$value)';
}

final class FirebaseSqlFilterBuilderMatchRegexOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final String pattern;

  const FirebaseSqlFilterBuilderMatchRegexOperation({
    required this.column,
    required this.pattern,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.matchRegex(column, pattern);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderMatchRegexOperation(column=$column, pattern=$pattern)';
}

final class FirebaseSqlFilterBuilderImatchRegexOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final String pattern;

  const FirebaseSqlFilterBuilderImatchRegexOperation({
    required this.column,
    required this.pattern,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.imatchRegex(column, pattern);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderImatchRegexOperation(column=$column, pattern=$pattern)';
}

final class FirebaseSqlFilterBuilderLikeAllOfOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final List<String> patterns;

  const FirebaseSqlFilterBuilderLikeAllOfOperation({
    required this.column,
    required this.patterns,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.likeAllOf(column, patterns);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderLikeAllOfOperation(column=$column, patterns=$patterns)';
}

final class FirebaseSqlFilterBuilderLikeAnyOfOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final List<String> patterns;

  const FirebaseSqlFilterBuilderLikeAnyOfOperation({
    required this.column,
    required this.patterns,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.likeAnyOf(column, patterns);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderLikeAnyOfOperation(column=$column, patterns=$patterns)';
}

final class FirebaseSqlFilterBuilderIlikeAllOfOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final List<String> patterns;

  const FirebaseSqlFilterBuilderIlikeAllOfOperation({
    required this.column,
    required this.patterns,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.ilikeAllOf(column, patterns);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderIlikeAllOfOperation(column=$column, patterns=$patterns)';
}

final class FirebaseSqlFilterBuilderIlikeAnyOfOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final List<String> patterns;

  const FirebaseSqlFilterBuilderIlikeAnyOfOperation({
    required this.column,
    required this.patterns,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.ilikeAnyOf(column, patterns);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderIlikeAnyOfOperation(column=$column, patterns=$patterns)';
}

final class FirebaseSqlFilterBuilderIsFilterOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final bool? value;

  const FirebaseSqlFilterBuilderIsFilterOperation({
    required this.column,
    required this.value,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.isFilter(column, value);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderIsFilterOperation(column=$column, value=$value)';
}

final class FirebaseSqlFilterBuilderInFilterOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final List<dynamic> values;

  const FirebaseSqlFilterBuilderInFilterOperation({
    required this.column,
    required this.values,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.inFilter(column, values);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderInFilterOperation(column=$column, values=$values)';
}

final class FirebaseSqlFilterBuilderNotInFilterOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final List<dynamic> values;

  const FirebaseSqlFilterBuilderNotInFilterOperation({
    required this.column,
    required this.values,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.notInFilter(column, values);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderNotInFilterOperation(column=$column, values=$values)';
}

final class FirebaseSqlFilterBuilderContainsOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final Object value;

  const FirebaseSqlFilterBuilderContainsOperation({
    required this.column,
    required this.value,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.contains(column, value);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderContainsOperation(column=$column, value=$value)';
}

final class FirebaseSqlFilterBuilderContainedByOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final Object value;

  const FirebaseSqlFilterBuilderContainedByOperation({
    required this.column,
    required this.value,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.containedBy(column, value);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderContainedByOperation(column=$column, value=$value)';
}

final class FirebaseSqlFilterBuilderOverlapsOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final Object value;

  const FirebaseSqlFilterBuilderOverlapsOperation({
    required this.column,
    required this.value,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.overlaps(column, value);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderOverlapsOperation(column=$column, value=$value)';
}

final class FirebaseSqlFilterBuilderTextSearchOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final String query;
  final String? config;
  final TextSearchType? type;

  const FirebaseSqlFilterBuilderTextSearchOperation({
    required this.column,
    required this.query,
    this.config,
    this.type,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.textSearch(
    column,
    query,
    config: config,
    type: type,
  );

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderTextSearchOperation(column=$column, query=$query, config=$config, type=$type)';
}

final class FirebaseSqlFilterBuilderMatchOperation
    extends FirebaseSqlFilterBuilderOperation {
  final Map<String, Object> query;

  const FirebaseSqlFilterBuilderMatchOperation({required this.query});

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.match(query);

  @override
  String toString() => 'FirebaseSqlFilterBuilderMatchOperation(query=$query)';
}

final class FirebaseSqlFilterBuilderIsDistinctOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String column;
  final Object? value;

  const FirebaseSqlFilterBuilderIsDistinctOperation({
    required this.column,
    required this.value,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.isDistinct(column, value);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderIsDistinctOperation(column=$column, value=$value)';
}

final class FirebaseSqlFilterBuilderRetryOperation
    extends FirebaseSqlFilterBuilderOperation {
  final bool enabled;

  const FirebaseSqlFilterBuilderRetryOperation({required this.enabled});

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.retry(enabled: enabled);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderRetryOperation(enabled=$enabled)';
}

final class FirebaseSqlFilterBuilderSetHeaderOperation
    extends FirebaseSqlFilterBuilderOperation {
  final String key;
  final String value;

  const FirebaseSqlFilterBuilderSetHeaderOperation({
    required this.key,
    required this.value,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.setHeader(key, value);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderSetHeaderOperation(key=$key, value=$value)';
}

final class FirebaseSqlFilterBuilderAbortSignalOperation
    extends FirebaseSqlFilterBuilderOperation {
  final Future<void> abortSignal;

  const FirebaseSqlFilterBuilderAbortSignalOperation({
    required this.abortSignal,
  });

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.abortSignal(abortSignal);

  @override
  String toString() =>
      'FirebaseSqlFilterBuilderAbortSignalOperation(abortSignal=$abortSignal)';
}

final class FirebaseSqlFilterBuilderStripNullsOperation
    extends FirebaseSqlFilterBuilderOperation {
  const FirebaseSqlFilterBuilderStripNullsOperation();

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlFilterBuilder firebaseSqlFilterBuilder,
  ) => firebaseSqlFilterBuilder.stripNulls();

  @override
  String toString() => 'FirebaseSqlFilterBuilderStripNullsOperation()';
}

extension FirebaseSqlTransformBuilderAny on Any {
  Generator<FirebaseSqlTransformBuilderRetryOperation>
  get firebaseSqlTransformBuilderRetryOperation => any.bool.map(
    (enabled) => FirebaseSqlTransformBuilderRetryOperation(enabled: enabled),
  );

  Generator<FirebaseSqlTransformBuilderSetHeaderOperation>
  get firebaseSqlTransformBuilderSetHeaderOperation => any.combine2(
    any.letters,
    any.letters,
    (key, value) =>
        FirebaseSqlTransformBuilderSetHeaderOperation(key: key, value: value),
  );

  Generator<FirebaseSqlTransformBuilderAbortSignalOperation>
  get firebaseSqlTransformBuilderAbortSignalOperation => any.simple(
    generate: (random, size) => FirebaseSqlTransformBuilderAbortSignalOperation(
      abortSignal: Completer<void>().future,
    ),
    shrink: (input) => [],
  );

  Generator<FirebaseSqlTransformBuilderSelectOperation>
  get firebaseSqlTransformBuilderSelectOperation => any.letters.map(
    (columns) => FirebaseSqlTransformBuilderSelectOperation(columns: columns),
  );

  Generator<FirebaseSqlTransformBuilderOrderOperation>
  get firebaseSqlTransformBuilderOrderOperation => any.combine4(
    any.letters,
    any.bool,
    any.either(null_, any.bool),
    any.either(null_, any.letters),
    (column, ascending, nullsFirst, referencedTable) =>
        FirebaseSqlTransformBuilderOrderOperation(
          column: column,
          ascending: ascending,
          nullsFirst: nullsFirst,
          referencedTable: referencedTable,
        ),
  );

  Generator<FirebaseSqlTransformBuilderLimitOperation>
  get firebaseSqlTransformBuilderLimitOperation => any.combine2(
    any.positiveIntOrZero,
    any.either(null_, any.letters),
    (count, referencedTable) => FirebaseSqlTransformBuilderLimitOperation(
      count: count,
      referencedTable: referencedTable,
    ),
  );

  Generator<FirebaseSqlTransformBuilderRangeOperation>
  get firebaseSqlTransformBuilderRangeOperation => any.combine3(
    any.positiveIntOrZero,
    any.positiveIntOrZero,
    any.either(null_, any.letters),
    (from, to, referencedTable) => FirebaseSqlTransformBuilderRangeOperation(
      from: from,
      to: to,
      referencedTable: referencedTable,
    ),
  );

  Generator<FirebaseSqlTransformBuilderSingleOperation>
  get firebaseSqlTransformBuilderSingleOperation =>
      always(const FirebaseSqlTransformBuilderSingleOperation());

  Generator<FirebaseSqlTransformBuilderMaybeSingleOperation>
  get firebaseSqlTransformBuilderMaybeSingleOperation =>
      always(const FirebaseSqlTransformBuilderMaybeSingleOperation());

  Generator<FirebaseSqlTransformBuilderStripNullsOperation>
  get firebaseSqlTransformBuilderStripNullsOperation =>
      always(const FirebaseSqlTransformBuilderStripNullsOperation());

  Generator<FirebaseSqlTransformBuilderCsvOperation>
  get firebaseSqlTransformBuilderCsvOperation =>
      always(const FirebaseSqlTransformBuilderCsvOperation());

  Generator<FirebaseSqlTransformBuilderMaxAffectedOperation>
  get firebaseSqlTransformBuilderMaxAffectedOperation =>
      any.positiveIntOrZero.map(
        (value) =>
            FirebaseSqlTransformBuilderMaxAffectedOperation(value: value),
      );

  Generator<FirebaseSqlTransformBuilderHeadOperation>
  get firebaseSqlTransformBuilderHeadOperation =>
      always(const FirebaseSqlTransformBuilderHeadOperation());

  Generator<FirebaseSqlTransformBuilderGeoJsonOperation>
  get firebaseSqlTransformBuilderGeoJsonOperation =>
      always(const FirebaseSqlTransformBuilderGeoJsonOperation());

  Generator<FirebaseSqlTransformBuilderExplainOperation>
  get firebaseSqlTransformBuilderExplainOperation => any.combine6(
    any.bool,
    any.bool,
    any.bool,
    any.bool,
    any.bool,
    any.choose(ExplainFormat.values),
    (analyze, verbose, settings, buffers, wal, format) =>
        FirebaseSqlTransformBuilderExplainOperation(
          analyze: analyze,
          verbose: verbose,
          settings: settings,
          buffers: buffers,
          wal: wal,
          format: format,
        ),
  );

  Generator<FirebaseSqlTransformBuilderOperation<FirebaseSqlTransformBuilder>>
  get firebaseSqlTransformBuilderSelfTypeOperation => oneOf([
    firebaseSqlTransformBuilderRetryOperation,
    firebaseSqlTransformBuilderSetHeaderOperation,
    firebaseSqlTransformBuilderAbortSignalOperation,
    firebaseSqlTransformBuilderSelectOperation,
    firebaseSqlTransformBuilderOrderOperation,
    firebaseSqlTransformBuilderLimitOperation,
    firebaseSqlTransformBuilderRangeOperation,
    firebaseSqlTransformBuilderStripNullsOperation,
  ]);

  Generator<FirebaseSqlTransformBuilderOperation<FirebaseSqlTransformBuilder>>
  get firebaseSqlTransformBuilderSelfTypeOperationWithMaxAffected => oneOf([
    firebaseSqlTransformBuilderRetryOperation,
    firebaseSqlTransformBuilderSetHeaderOperation,
    firebaseSqlTransformBuilderAbortSignalOperation,
    firebaseSqlTransformBuilderSelectOperation,
    firebaseSqlTransformBuilderOrderOperation,
    firebaseSqlTransformBuilderLimitOperation,
    firebaseSqlTransformBuilderRangeOperation,
    firebaseSqlTransformBuilderStripNullsOperation,
    firebaseSqlTransformBuilderMaxAffectedOperation,
  ]);

  Generator<FirebaseSqlTransformBuilderOperation<FirebaseSqlBuilder>>
  get firebaseSqlTransformBuilderBuilderTypeOperation => oneOf([
    firebaseSqlTransformBuilderSingleOperation,
    firebaseSqlTransformBuilderMaybeSingleOperation,
    firebaseSqlTransformBuilderCsvOperation,
    firebaseSqlTransformBuilderHeadOperation,
    firebaseSqlTransformBuilderGeoJsonOperation,
    firebaseSqlTransformBuilderExplainOperation,
  ]);
}

sealed class FirebaseSqlTransformBuilderOperation<T> {
  const FirebaseSqlTransformBuilderOperation();

  T apply(FirebaseSqlTransformBuilder firebaseSqlTransformBuilder);
}

final class FirebaseSqlTransformBuilderRetryOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlTransformBuilder> {
  final bool enabled;

  const FirebaseSqlTransformBuilderRetryOperation({required this.enabled});

  @override
  FirebaseSqlTransformBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.retry(enabled: enabled);

  @override
  String toString() =>
      'FirebaseSqlTransformBuilderRetryOperation(enabled=$enabled)';
}

final class FirebaseSqlTransformBuilderSetHeaderOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlTransformBuilder> {
  final String key;
  final String value;

  const FirebaseSqlTransformBuilderSetHeaderOperation({
    required this.key,
    required this.value,
  });

  @override
  FirebaseSqlTransformBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.setHeader(key, value);

  @override
  String toString() =>
      'FirebaseSqlTransformBuilderSetHeaderOperation(key=$key, value=$value)';
}

final class FirebaseSqlTransformBuilderAbortSignalOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlTransformBuilder> {
  final Future<void> abortSignal;

  const FirebaseSqlTransformBuilderAbortSignalOperation({
    required this.abortSignal,
  });

  @override
  FirebaseSqlTransformBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.abortSignal(abortSignal);

  @override
  String toString() =>
      'FirebaseSqlTransformBuilderAbortSignalOperation(abortSignal=$abortSignal)';
}

final class FirebaseSqlTransformBuilderSelectOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlTransformBuilder> {
  final String columns;

  const FirebaseSqlTransformBuilderSelectOperation({required this.columns});

  @override
  FirebaseSqlTransformBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.select(columns);

  @override
  String toString() =>
      'FirebaseSqlTransformBuilderSelectOperation(columns=$columns)';
}

final class FirebaseSqlTransformBuilderOrderOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlTransformBuilder> {
  final String column;
  final bool ascending;
  final bool? nullsFirst;
  final String? referencedTable;

  const FirebaseSqlTransformBuilderOrderOperation({
    required this.column,
    required this.ascending,
    this.nullsFirst,
    this.referencedTable,
  });

  @override
  FirebaseSqlTransformBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.order(
    column,
    ascending: ascending,
    nullsFirst: nullsFirst,
    referencedTable: referencedTable,
  );

  @override
  String toString() =>
      'FirebaseSqlTransformBuilderOrderOperation(column=$column, ascending=$ascending, nullsFirst=$nullsFirst, referencedTable=$referencedTable)';
}

final class FirebaseSqlTransformBuilderLimitOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlTransformBuilder> {
  final int count;
  final String? referencedTable;

  const FirebaseSqlTransformBuilderLimitOperation({
    required this.count,
    this.referencedTable,
  });

  @override
  FirebaseSqlTransformBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.limit(
    count,
    referencedTable: referencedTable,
  );

  @override
  String toString() =>
      'FirebaseSqlTransformBuilderLimitOperation(count=$count, referencedTable=$referencedTable)';
}

final class FirebaseSqlTransformBuilderRangeOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlTransformBuilder> {
  final int from;
  final int to;
  final String? referencedTable;

  const FirebaseSqlTransformBuilderRangeOperation({
    required this.from,
    required this.to,
    this.referencedTable,
  });

  @override
  FirebaseSqlTransformBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.range(
    from,
    to,
    referencedTable: referencedTable,
  );

  @override
  String toString() =>
      'FirebaseSqlTransformBuilderRangeOperation(from=$from, to=$to, referencedTable=$referencedTable)';
}

final class FirebaseSqlTransformBuilderSingleOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlBuilder> {
  const FirebaseSqlTransformBuilderSingleOperation();

  @override
  FirebaseSqlBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.single();

  @override
  String toString() => 'FirebaseSqlTransformBuilderSingleOperation()';
}

final class FirebaseSqlTransformBuilderMaybeSingleOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlBuilder> {
  const FirebaseSqlTransformBuilderMaybeSingleOperation();

  @override
  FirebaseSqlBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.maybeSingle();

  @override
  String toString() => 'FirebaseSqlTransformBuilderMaybeSingleOperation()';
}

final class FirebaseSqlTransformBuilderStripNullsOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlTransformBuilder> {
  const FirebaseSqlTransformBuilderStripNullsOperation();

  @override
  FirebaseSqlTransformBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.stripNulls();

  @override
  String toString() => 'FirebaseSqlTransformBuilderStripNullsOperation()';
}

final class FirebaseSqlTransformBuilderCsvOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlBuilder> {
  const FirebaseSqlTransformBuilderCsvOperation();

  @override
  FirebaseSqlBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.csv();

  @override
  String toString() => 'FirebaseSqlTransformBuilderCsvOperation()';
}

final class FirebaseSqlTransformBuilderMaxAffectedOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlTransformBuilder> {
  final int value;

  const FirebaseSqlTransformBuilderMaxAffectedOperation({required this.value});

  @override
  FirebaseSqlTransformBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.maxAffected(value);

  @override
  String toString() =>
      'FirebaseSqlTransformBuilderMaxAffectedOperation(value=$value)';
}

final class FirebaseSqlTransformBuilderHeadOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlBuilder> {
  const FirebaseSqlTransformBuilderHeadOperation();

  @override
  FirebaseSqlBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.head();

  @override
  String toString() => 'FirebaseSqlTransformBuilderHeadOperation()';
}

final class FirebaseSqlTransformBuilderGeoJsonOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlBuilder> {
  const FirebaseSqlTransformBuilderGeoJsonOperation();

  @override
  FirebaseSqlBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.geojson();

  @override
  String toString() => 'FirebaseSqlTransformBuilderGeoJsonOperation()';
}

final class FirebaseSqlTransformBuilderExplainOperation
    extends FirebaseSqlTransformBuilderOperation<FirebaseSqlBuilder> {
  final bool analyze;
  final bool verbose;
  final bool settings;
  final bool buffers;
  final bool wal;
  final ExplainFormat format;

  const FirebaseSqlTransformBuilderExplainOperation({
    required this.analyze,
    required this.verbose,
    required this.settings,
    required this.buffers,
    required this.wal,
    required this.format,
  });

  @override
  FirebaseSqlBuilder apply(
    FirebaseSqlTransformBuilder firebaseSqlTransformBuilder,
  ) => firebaseSqlTransformBuilder.explain(
    analyze: analyze,
    verbose: verbose,
    settings: settings,
    buffers: buffers,
    wal: wal,
    format: format,
  );

  @override
  String toString() =>
      'FirebaseSqlTransformBuilderExplainOperation('
      'analyze: $analyze, '
      'verbose: $verbose, '
      'settings: $settings, '
      'buffers: $buffers, '
      'wal: $wal, '
      'format: $format)';
}

extension FirebaseSqlQueryBuilderAny on Any {
  Generator<FirebaseSqlQueryBuilderSelectOperation>
  get firebaseSqlQueryBuilderSelectOperation => any.letters.map(
    (columns) => FirebaseSqlQueryBuilderSelectOperation(columns: columns),
  );

  Generator<Object> get firebaseSqlQueryBuilderInsertValue => either(
    firebaseSqlQueryBuilderInsertMapValue,
    firebaseSqlQueryBuilderInsertListValue,
  );

  Generator<List<String>> get firebaseSqlQueryBuilderInsertColumnNames =>
      listWithLengthInRange(1, 5, letters);

  Generator<Map<String, dynamic>> get firebaseSqlQueryBuilderInsertMapValue =>
      firebaseSqlQueryBuilderInsertColumnNames.bind(
        (columnNames) => mapWithKeys(columnNames, jsonEncodeableScalarOrNull),
      );

  Generator<List<Map<String, dynamic>>>
  get firebaseSqlQueryBuilderInsertListValue =>
      firebaseSqlQueryBuilderInsertColumnNames.bind(
        (columnNames) => listWithLengthInRange(
          1,
          5,
          mapWithKeys(columnNames, jsonEncodeableScalarOrNull),
        ),
      );

  Generator<Map<K, V>> mapWithKeys<K, V>(List<K> keys, Generator<V> values) =>
      listWithLength(keys.length, values).map((values) {
        Map<K, V> map = {};
        final valueIterator = values.iterator;
        for (final key in keys) {
          valueIterator.moveNext();
          map[key] = valueIterator.current;
        }
        return map;
      });

  Generator<FirebaseSqlQueryBuilderInsertOperation>
  get firebaseSqlQueryBuilderInsertOperation => any.combine2(
    firebaseSqlQueryBuilderInsertValue,
    any.bool,
    (values, defaultToNull) => FirebaseSqlQueryBuilderInsertOperation(
      values: values,
      defaultToNull: defaultToNull,
    ),
  );

  Generator<FirebaseSqlQueryBuilderUpsertOperation>
  get firebaseSqlQueryBuilderUpsertOperation => any.combine4(
    firebaseSqlQueryBuilderInsertValue,
    any.either(any.null_, any.letters),
    any.bool,
    any.bool,
    (values, onConflict, ignoreDuplicates, defaultToNull) =>
        FirebaseSqlQueryBuilderUpsertOperation(
          values: values,
          onConflict: onConflict,
          ignoreDuplicates: ignoreDuplicates,
          defaultToNull: defaultToNull,
        ),
  );

  Generator<FirebaseSqlQueryBuilderUpdateOperation>
  get firebaseSqlQueryBuilderUpdateOperation =>
      firebaseSqlQueryBuilderInsertMapValue.map(
        (values) => FirebaseSqlQueryBuilderUpdateOperation(values: values),
      );

  Generator<FirebaseSqlQueryBuilderDeleteOperation>
  get firebaseSqlQueryBuilderDeleteOperation =>
      always(const FirebaseSqlQueryBuilderDeleteOperation());

  Generator<FirebaseSqlQueryBuilderCountOperation>
  get firebaseSqlQueryBuilderCountOperation => any
      .either(null_, any.choose(CountOption.values))
      .map((option) => FirebaseSqlQueryBuilderCountOperation(option: option));

  Generator<FirebaseSqlQueryBuilderOperation<FirebaseSqlFilterBuilder>>
  get firebaseSqlQueryBuilderFilterTypeOperation => oneOf([
    firebaseSqlQueryBuilderSelectOperation,
    firebaseSqlQueryBuilderUpdateOperation,
    firebaseSqlQueryBuilderDeleteOperation,
    firebaseSqlQueryBuilderCountOperation,
  ]);

  Generator<FirebaseSqlQueryBuilderOperation<FirebaseSqlTransformBuilder>>
  get firebaseSqlQueryBuilderTransformTypeOperation => oneOf([
    firebaseSqlQueryBuilderInsertOperation,
    firebaseSqlQueryBuilderUpsertOperation,
  ]);
}

sealed class FirebaseSqlQueryBuilderOperation<T> {
  const FirebaseSqlQueryBuilderOperation();

  T apply(FirebaseSqlQueryBuilder firebaseSqlQueryBuilder);
}

final class FirebaseSqlQueryBuilderSelectOperation
    extends FirebaseSqlQueryBuilderOperation<FirebaseSqlFilterBuilder> {
  final String columns;

  const FirebaseSqlQueryBuilderSelectOperation({required this.columns});

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlQueryBuilder firebaseSqlQueryBuilder,
  ) => firebaseSqlQueryBuilder.select(columns);

  @override
  String toString() =>
      'FirebaseSqlQueryBuilderSelectOperation(columns=$columns)';
}

final class FirebaseSqlQueryBuilderInsertOperation
    extends FirebaseSqlQueryBuilderOperation<FirebaseSqlTransformBuilder> {
  final Object values;
  final bool defaultToNull;

  const FirebaseSqlQueryBuilderInsertOperation({
    required this.values,
    required this.defaultToNull,
  });

  @override
  FirebaseSqlTransformBuilder apply(
    FirebaseSqlQueryBuilder firebaseSqlQueryBuilder,
  ) => firebaseSqlQueryBuilder.insert(values, defaultToNull: defaultToNull);

  @override
  String toString() =>
      'FirebaseSqlQueryBuilderInsertOperation(values=$values, defaultToNull=$defaultToNull)';
}

final class FirebaseSqlQueryBuilderUpsertOperation
    extends FirebaseSqlQueryBuilderOperation<FirebaseSqlTransformBuilder> {
  final Object values;
  final String? onConflict;
  final bool ignoreDuplicates;
  final bool defaultToNull;

  const FirebaseSqlQueryBuilderUpsertOperation({
    required this.values,
    required this.onConflict,
    required this.ignoreDuplicates,
    required this.defaultToNull,
  });

  @override
  FirebaseSqlTransformBuilder apply(
    FirebaseSqlQueryBuilder firebaseSqlQueryBuilder,
  ) => firebaseSqlQueryBuilder.upsert(
    values,
    onConflict: onConflict,
    ignoreDuplicates: ignoreDuplicates,
    defaultToNull: defaultToNull,
  );

  @override
  String toString() =>
      'FirebaseSqlQueryBuilderUpsertOperation(values=$values, onConflict=$onConflict, ignoreDuplicates=$ignoreDuplicates, defaultToNull=$defaultToNull)';
}

final class FirebaseSqlQueryBuilderUpdateOperation
    extends FirebaseSqlQueryBuilderOperation<FirebaseSqlFilterBuilder> {
  final Map<dynamic, dynamic> values;

  const FirebaseSqlQueryBuilderUpdateOperation({required this.values});

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlQueryBuilder firebaseSqlQueryBuilder,
  ) => firebaseSqlQueryBuilder.update(values);

  @override
  String toString() => 'FirebaseSqlQueryBuilderUpdateOperation(values=$values)';
}

final class FirebaseSqlQueryBuilderDeleteOperation
    extends FirebaseSqlQueryBuilderOperation<FirebaseSqlFilterBuilder> {
  const FirebaseSqlQueryBuilderDeleteOperation();

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlQueryBuilder firebaseSqlQueryBuilder,
  ) => firebaseSqlQueryBuilder.delete();

  @override
  String toString() => 'FirebaseSqlQueryBuilderDeleteOperation()';
}

final class FirebaseSqlQueryBuilderCountOperation
    extends FirebaseSqlQueryBuilderOperation<FirebaseSqlFilterBuilder> {
  final CountOption? option;

  const FirebaseSqlQueryBuilderCountOperation({required this.option});

  @override
  FirebaseSqlFilterBuilder apply(
    FirebaseSqlQueryBuilder firebaseSqlQueryBuilder,
  ) => option != null
      ? firebaseSqlQueryBuilder.count(option!)
      : firebaseSqlQueryBuilder.count();

  @override
  String toString() => 'FirebaseSqlQueryBuilderCountOperation(option=$option)';
}

extension FirebaseSqlBuilderAny on Any {
  Generator<FirebaseSqlBuilderRetryOperation>
  get firebaseSqlBuilderRetryOperation => any.bool.map(
    (enabled) => FirebaseSqlBuilderRetryOperation(enabled: enabled),
  );

  Generator<FirebaseSqlBuilderSetHeaderOperation>
  get firebaseSqlBuilderSetHeaderOperation => any.combine2(
    any.letters,
    any.letters,
    (key, value) =>
        FirebaseSqlBuilderSetHeaderOperation(key: key, value: value),
  );

  Generator<FirebaseSqlBuilderAbortSignalOperation>
  get firebaseSqlBuilderAbortSignalOperation => any.simple(
    generate: (random, size) => FirebaseSqlBuilderAbortSignalOperation(
      abortSignal: Completer<void>().future,
    ),
    shrink: (input) => [],
  );

  Generator<FirebaseSqlBuilderStripNullsOperation>
  get firebaseSqlBuilderStripNullsOperation =>
      always(const FirebaseSqlBuilderStripNullsOperation());

  Generator<FirebaseSqlBuilderCountOperation>
  get firebaseSqlBuilderCountOperation => any
      .either(any.null_, any.choose(CountOption.values))
      .map((count) => FirebaseSqlBuilderCountOperation(count: count));

  Generator<FirebaseSqlBuilderWithConverterOperation>
  get firebaseSqlBuilderWithConverterOperation => any.simple(
    generate: (random, size) => const FirebaseSqlBuilderWithConverterOperation(
      converter: _identityConverter,
    ),
    shrink: (input) => [],
  );

  Generator<FirebaseSqlBuilderOperation> get firebaseSqlBuilderOperation =>
      oneOf([
        firebaseSqlBuilderRetryOperation,
        firebaseSqlBuilderSetHeaderOperation,
        firebaseSqlBuilderAbortSignalOperation,
        firebaseSqlBuilderStripNullsOperation,
        firebaseSqlBuilderCountOperation,
        firebaseSqlBuilderWithConverterOperation,
      ]);
}

sealed class FirebaseSqlBuilderOperation {
  const FirebaseSqlBuilderOperation();

  FirebaseSqlBuilder apply(FirebaseSqlBuilder firebaseSqlBuilder);
}

final class FirebaseSqlBuilderRetryOperation
    extends FirebaseSqlBuilderOperation {
  final bool enabled;

  const FirebaseSqlBuilderRetryOperation({required this.enabled});

  @override
  FirebaseSqlBuilder apply(FirebaseSqlBuilder firebaseSqlBuilder) =>
      firebaseSqlBuilder.retry(enabled: enabled);

  @override
  String toString() => 'FirebaseSqlBuilderRetryOperation(enabled=$enabled)';
}

final class FirebaseSqlBuilderSetHeaderOperation
    extends FirebaseSqlBuilderOperation {
  final String key;
  final String value;

  const FirebaseSqlBuilderSetHeaderOperation({
    required this.key,
    required this.value,
  });

  @override
  FirebaseSqlBuilder apply(FirebaseSqlBuilder firebaseSqlBuilder) =>
      firebaseSqlBuilder.setHeader(key, value);

  @override
  String toString() =>
      'FirebaseSqlBuilderSetHeaderOperation(key=$key, value=$value)';
}

final class FirebaseSqlBuilderAbortSignalOperation
    extends FirebaseSqlBuilderOperation {
  final Future<void> abortSignal;

  const FirebaseSqlBuilderAbortSignalOperation({required this.abortSignal});

  @override
  FirebaseSqlBuilder apply(FirebaseSqlBuilder firebaseSqlBuilder) =>
      firebaseSqlBuilder.abortSignal(abortSignal);

  @override
  String toString() =>
      'FirebaseSqlBuilderAbortSignalOperation(abortSignal=$abortSignal)';
}

final class FirebaseSqlBuilderStripNullsOperation
    extends FirebaseSqlBuilderOperation {
  const FirebaseSqlBuilderStripNullsOperation();

  @override
  FirebaseSqlBuilder apply(FirebaseSqlBuilder firebaseSqlBuilder) =>
      firebaseSqlBuilder.stripNulls();

  @override
  String toString() => 'FirebaseSqlBuilderStripNullsOperation()';
}

final class FirebaseSqlBuilderCountOperation
    extends FirebaseSqlBuilderOperation {
  final CountOption? count;

  const FirebaseSqlBuilderCountOperation({this.count});

  @override
  FirebaseSqlBuilder apply(FirebaseSqlBuilder firebaseSqlBuilder) =>
      count == null
      ? firebaseSqlBuilder.count()
      : firebaseSqlBuilder.count(count!);

  @override
  String toString() => 'FirebaseSqlBuilderCountOperation(count=$count)';
}

final class FirebaseSqlBuilderWithConverterOperation
    extends FirebaseSqlBuilderOperation {
  final FirebaseSqlConverter converter;

  const FirebaseSqlBuilderWithConverterOperation({required this.converter});

  @override
  FirebaseSqlBuilder apply(FirebaseSqlBuilder firebaseSqlBuilder) =>
      firebaseSqlBuilder.withConverter(converter);

  @override
  String toString() =>
      'FirebaseSqlBuilderWithConverterOperation(converter=$converter)';
}
