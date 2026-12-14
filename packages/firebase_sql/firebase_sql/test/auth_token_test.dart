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

// ignore_for_file: avoid_redundant_argument_values

import 'dart:math' show Random;

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth, User;
import 'package:firebase_core/firebase_core.dart' show FirebaseApp;
import 'package:firebase_sql/firebase_sql.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glados/glados.dart' as glados;
import 'package:mockito/mockito.dart' show any, when;

import 'testing/glados/firebase_sql_builder_operations_glados.dart'
    show FirebaseSqlBuilderOperationsApplierAny;
import 'testing/mockito/mocks.dart' as mocks;
import 'testing/mockito/mocks.mocks.dart' show MockFirebaseAuth, MockUser;
import 'testing/recording_http_client.dart' show RecordingHttpClient;

void main() {
  group('FirebaseAuth token integration', () {
    glados.Glados(glados.any.firebaseSqlOperationsApplier()).test(
      'omits auth token header when FirebaseAuth service is null',
      (applier) async {
        final (firebaseSql, recordingHttpClient) = _firebaseSqlWithAuth(
          firebaseAuth: null,
          headers: applier.headers,
        );
        try {
          final builder = applier.apply(firebaseSql);
          await builder;

          recordingHttpClient.expectAllRequestsOmitHeader(
            'X-Firebase-Auth-Token',
            expectedCount: 1,
          );
        } finally {
          await firebaseSql.terminate();
        }
      },
    );

    glados.Glados(glados.any.firebaseSqlOperationsApplier()).test(
      'omits auth token header when FirebaseAuth.currentUser is null',
      (applier) async {
        final (firebaseSql, recordingHttpClient) = _firebaseSqlWithCurrentUser(
          user: null,
          headers: applier.headers,
        );
        try {
          final builder = applier.apply(firebaseSql);
          await builder;

          recordingHttpClient.expectAllRequestsOmitHeader(
            'X-Firebase-Auth-Token',
            expectedCount: 1,
          );
        } finally {
          await firebaseSql.terminate();
        }
      },
    );

    glados.Glados(glados.any.firebaseSqlOperationsApplier()).test(
      'omits auth token header when currentUser.getIdToken() returns null',
      (applier) async {
        final (firebaseSql, recordingHttpClient) = _firebaseSqlWithAuthToken(
          token: null,
          headers: applier.headers,
        );
        try {
          final builder = applier.apply(firebaseSql);
          await builder;

          recordingHttpClient.expectAllRequestsOmitHeader(
            'X-Firebase-Auth-Token',
            expectedCount: 1,
          );
        } finally {
          await firebaseSql.terminate();
        }
      },
    );

    glados.Glados2(
      glados.any.firebaseSqlOperationsApplier(),
      glados.any.nonEmptyLetters,
    ).test(
      'includes auth token header when currentUser.getIdToken() returns non-null',
      (applier, token) async {
        final (firebaseSql, recordingHttpClient) = _firebaseSqlWithAuthToken(
          token: token,
          headers: applier.headers,
        );
        try {
          final builder = applier.apply(firebaseSql);
          await builder;

          recordingHttpClient.expectAllRequestsIncludeHeader(
            'X-Firebase-Auth-Token',
            token,
            expectedCount: 1,
          );
        } finally {
          await firebaseSql.terminate();
        }
      },
    );

    glados.Glados(
      _authStateTransitionsGenerator(maxTransitions: 5).bind(
        (transitioner) => glados.any
            .listWithLength(
              transitioner.transitions.length + 1,
              glados.any.firebaseSqlOperationsApplier(),
            )
            .map((operations) => (transitioner, operations)),
      ),
    ).test('updates auth token header across auth state transitions', (
      testParameters,
    ) async {
      final transitioner = testParameters.$1;
      final operations = testParameters.$2.iterator;
      final (firebaseSql, recordingHttpClient) = _firebaseSqlWithApp(
        firebaseApp: transitioner.firebaseApp,
        headers: testParameters.$2.first.headers,
      );
      try {
        // Apply the "initial state"
        transitioner.initialState.apply();
        operations.moveNext();
        await operations.current.apply(firebaseSql);

        for (final transition in transitioner.transitions) {
          transition.apply();

          operations.moveNext();
          await operations.current.apply(firebaseSql);

          recordingHttpClient.expectLastRequestHeaderValue(
            'X-Firebase-Auth-Token',
            expectedValue: transition.expectedToken,
          );
        }
      } finally {
        await firebaseSql.terminate();
      }
    });
  });
}

(FirebaseSql, RecordingHttpClient) _firebaseSqlWithApp({
  required FirebaseApp firebaseApp,
  Map<String, String>? headers,
}) {
  final RecordingHttpClient recordingHttpClient = RecordingHttpClient();
  final firebaseSql = FirebaseSql.instanceFor(
    app: firebaseApp,
    config: const ServiceConfig(
      serviceId: 'test-service',
      location: 'us-central1',
    ),
    settings: FirebaseSqlSettings(
      headers: headers ?? const {},
      httpClientFactory: () => recordingHttpClient,
    ),
  );

  return (firebaseSql, recordingHttpClient);
}

(FirebaseSql, RecordingHttpClient) _firebaseSqlWithAuth({
  FirebaseAuth? firebaseAuth,
  Map<String, String>? headers,
}) {
  final mockFirebaseApp = mocks.mockFirebaseApp();
  _mockAppAuth(mockFirebaseApp, firebaseAuth);
  return _firebaseSqlWithApp(firebaseApp: mockFirebaseApp, headers: headers);
}

(FirebaseSql, RecordingHttpClient) _firebaseSqlWithAuthToken({
  String? token,
  Map<String, String>? headers,
}) {
  final firebaseUser = MockUser();
  _mockUserToken(firebaseUser, token);
  return _firebaseSqlWithCurrentUser(user: firebaseUser, headers: headers);
}

(FirebaseSql, RecordingHttpClient) _firebaseSqlWithCurrentUser({
  User? user,
  Map<String, String>? headers,
}) {
  final firebaseAuth = MockFirebaseAuth();
  _mockAuthUser(firebaseAuth, user);
  return _firebaseSqlWithAuth(firebaseAuth: firebaseAuth, headers: headers);
}

typedef _AuthStateTransitions = ({
  FirebaseApp firebaseApp,
  _AuthStateTransition initialState,
  List<_AuthStateTransition> transitions,
});

typedef _AuthStateTransition = ({
  void Function() apply,
  String? expectedToken,
  String description,
});

glados.Generator<_AuthStateTransitions> _authStateTransitionsGenerator({
  required int maxTransitions,
}) {
  return (random, size) {
    final builder = _AuthStateTransitionsBuilder(
      random: random,
      size: size,
      maxTransitions: maxTransitions,
    );
    return glados.Shrinkable((
      firebaseApp: builder.firebaseApp,
      initialState: builder.initialState,
      transitions: builder.generateTransitions(),
    ), () => const []);
  };
}

class _AuthStateTransitionsBuilder {
  _AuthStateTransitionsBuilder({
    required this.random,
    required this.size,
    required this.maxTransitions,
  }) : firebaseApp = mocks.mockFirebaseApp() {
    if (maxTransitions < 1) {
      throw RangeError.value(
        maxTransitions,
        'maxTransitions',
        'must be strictly greater than zero',
      );
    }

    final initialCategoryIndex = random.nextInt(4);
    if (initialCategoryIndex > 0) {
      _currentAuth = MockFirebaseAuth();
      if (initialCategoryIndex > 1) {
        _currentUser = MockUser();
        if (initialCategoryIndex > 2) {
          _currentToken = _randomToken();
        }
      }
    }

    final initialAuth = _currentAuth;
    final initialUser = _currentUser;
    final initialToken = _currentToken;
    initialState = (
      apply: () {
        _mockAppAuth(firebaseApp, initialAuth);
        if (initialAuth != null) {
          _mockAuthUser(initialAuth, initialUser);
          if (initialUser != null) {
            _mockUserToken(initialUser, initialToken);
          }
        }
      },
      expectedToken: initialToken,
      description: 'initial: ${_currentCategory.description}',
    );
  }

  final FirebaseApp firebaseApp;
  late final _AuthStateTransition initialState;
  final Random random;
  final int size;
  final int maxTransitions;

  MockFirebaseAuth? _currentAuth;
  MockUser? _currentUser;
  String? _currentToken;

  _AuthStateCategory get _currentCategory {
    if (_currentAuth == null) {
      return _AuthStateCategory.firebaseAuthIsNull;
    }
    if (_currentUser == null) {
      return _AuthStateCategory.firebaseAuthNonNullUserNull;
    }
    if (_currentToken == null) {
      return _AuthStateCategory.firebaseAuthNonNullUserNonNullTokenNull;
    }
    return _AuthStateCategory.firebaseAuthNonNullUserNonNullTokenNonNull;
  }

  String _randomToken() => glados.any.nonEmptyLetters(random, size).value;

  List<_AuthStateTransition> generateTransitions() {
    final transitionCount = 1 + random.nextInt(maxTransitions);
    final transitions = <_AuthStateTransition>[];

    for (var i = 0; i < transitionCount; i++) {
      final availableTransitions = _availableTransitionsFor(_currentCategory);
      final transitionBuilder =
          availableTransitions[random.nextInt(availableTransitions.length)];
      transitions.add(transitionBuilder());
    }

    return transitions;
  }

  List<_AuthStateTransition Function()> _availableTransitionsFor(
    _AuthStateCategory category,
  ) {
    return switch (category) {
      _AuthStateCategory.firebaseAuthIsNull => [
        _transitionSame,
        () => _transitionToNewAuth(hasUser: false, hasToken: false),
        () => _transitionToNewAuth(hasUser: true, hasToken: false),
        () => _transitionToNewAuth(hasUser: true, hasToken: true),
      ],
      _AuthStateCategory.firebaseAuthNonNullUserNull => [
        _transitionSame,
        _transitionToNullAuth,
        () => _transitionToSameAuthNewUser(hasToken: false),
        () => _transitionToSameAuthNewUser(hasToken: true),
        () => _transitionToNewAuth(hasUser: false, hasToken: false),
        () => _transitionToNewAuth(hasUser: true, hasToken: false),
        () => _transitionToNewAuth(hasUser: true, hasToken: true),
      ],
      _AuthStateCategory.firebaseAuthNonNullUserNonNullTokenNull => [
        _transitionSame,
        _transitionToNullAuth,
        () => _transitionToSameAuthSameUser(hasToken: true),
        () => _transitionToSameAuthNewUser(hasToken: false),
        () => _transitionToSameAuthNewUser(hasToken: true),
        () => _transitionToNewAuth(hasUser: false, hasToken: false),
        () => _transitionToNewAuth(hasUser: true, hasToken: false),
        () => _transitionToNewAuth(hasUser: true, hasToken: true),
      ],
      _AuthStateCategory.firebaseAuthNonNullUserNonNullTokenNonNull => [
        _transitionSame,
        _transitionToNullAuth,
        () => _transitionToSameAuthSameUser(hasToken: true),
        () => _transitionToSameAuthSameUser(hasToken: false),
        () => _transitionToSameAuthNewUser(hasToken: false),
        () => _transitionToSameAuthNewUser(hasToken: true),
        () => _transitionToNewAuth(hasUser: false, hasToken: false),
        () => _transitionToNewAuth(hasUser: true, hasToken: false),
        () => _transitionToNewAuth(hasUser: true, hasToken: true),
      ],
    };
  }

  _AuthStateTransition _transitionSame() {
    final expectedToken = _currentToken;
    return (
      apply: () {},
      expectedToken: expectedToken,
      description: '${_currentCategory.description} -> same',
    );
  }

  _AuthStateTransition _transitionToNullAuth() {
    final fromDescription = _currentCategory.description;
    _currentAuth = null;
    _currentUser = null;
    _currentToken = null;
    return (
      apply: () {
        _mockAppAuth(firebaseApp, null);
      },
      expectedToken: null,
      description: '$fromDescription -> null FirebaseAuth',
    );
  }

  _AuthStateTransition _transitionToNewAuth({
    required bool hasUser,
    required bool hasToken,
  }) {
    final fromCategory = _currentCategory;
    final newAuth = MockFirebaseAuth();
    final newUser = hasUser ? MockUser() : null;
    final token = hasToken ? _randomToken() : null;

    _currentAuth = newAuth;
    _currentUser = newUser;
    _currentToken = token;

    final prefix = fromCategory == _AuthStateCategory.firebaseAuthIsNull
        ? 'non-null FirebaseAuth'
        : 'different FirebaseAuth';
    final userDescription = switch ((hasUser, hasToken)) {
      (false, _) => 'null User',
      (true, false) => 'non-null User with null token',
      (true, true) => 'non-null User with non-null token',
    };

    return (
      apply: () {
        _mockAppAuth(firebaseApp, newAuth);
        _mockAuthUser(newAuth, newUser);
        if (newUser != null) {
          _mockUserToken(newUser, token);
        }
      },
      expectedToken: token,
      description:
          '${fromCategory.description} -> $prefix with $userDescription',
    );
  }

  _AuthStateTransition _transitionToSameAuthNewUser({required bool hasToken}) {
    final fromCategory = _currentCategory;
    final targetAuth = _currentAuth!;
    final newUser = MockUser();
    final token = hasToken ? _randomToken() : null;

    _currentUser = newUser;
    _currentToken = token;

    final userType =
        fromCategory == _AuthStateCategory.firebaseAuthNonNullUserNull
        ? 'non-null User'
        : 'different User';
    final tokenDescription = hasToken ? 'non-null token' : 'null token';

    return (
      apply: () {
        _mockAuthUser(targetAuth, newUser);
        _mockUserToken(newUser, token);
      },
      expectedToken: token,
      description:
          '${fromCategory.description} -> same FirebaseAuth with $userType with $tokenDescription',
    );
  }

  _AuthStateTransition _transitionToSameAuthSameUser({required bool hasToken}) {
    final fromCategory = _currentCategory;
    final targetUser = _currentUser!;
    final token = hasToken ? _randomToken() : null;

    _currentToken = token;

    final tokenDescription = switch ((hasToken, fromCategory)) {
      (false, _) => 'null token',
      (true, _AuthStateCategory.firebaseAuthNonNullUserNonNullTokenNonNull) =>
        'different non-null token',
      (true, _) => 'non-null token',
    };

    return (
      apply: () {
        _mockUserToken(targetUser, token);
      },
      expectedToken: token,
      description:
          '${fromCategory.description} -> same FirebaseAuth same User with $tokenDescription',
    );
  }
}

void _mockAppAuth(FirebaseApp app, FirebaseAuth? auth) {
  when(app.getService<FirebaseAuth>()).thenReturn(auth);
}

void _mockAuthUser(MockFirebaseAuth auth, User? user) {
  when(auth.currentUser).thenReturn(user);
}

void _mockUserToken(MockUser user, String? token) {
  when(user.getIdToken(any)).thenAnswer((_) async => token);
}

enum _AuthStateCategory {
  firebaseAuthIsNull('FirebaseAuth is null'),
  firebaseAuthNonNullUserNull('non-null FirebaseAuth with null User'),
  firebaseAuthNonNullUserNonNullTokenNull(
    'non-null FirebaseAuth with non-null User with null token',
  ),
  firebaseAuthNonNullUserNonNullTokenNonNull(
    'non-null FirebaseAuth with non-null User with non-null token',
  );

  const _AuthStateCategory(this.description);

  final String description;
}
