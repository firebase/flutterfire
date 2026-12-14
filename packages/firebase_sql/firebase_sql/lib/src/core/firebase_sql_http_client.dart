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

import 'dart:async'
    show Completer, TimeoutException, Timer, Zone, runZoned, unawaited;
import 'dart:collection' show LinkedHashMap;
import 'dart:convert' show utf8;
import 'dart:math' as math;
import 'dart:typed_data' show Uint8List;

import 'package:firebase_sql/firebase_sql.dart'
    show
        CountOption,
        FirebaseSqlErrorCode,
        FirebaseSqlException,
        FirebaseSqlExceptionCategory,
        RequestAbortedException;
import 'package:http/http.dart'
    show AbortableRequest, BaseClient, BaseRequest, Client, StreamedResponse;

import 'firebase_sql_headers.dart' show FirebaseSqlHeaders;
import 'jwt_utils.dart' show getAuthUidFromToken;

final Object _executionContextZoneKey = Object();

/// Per-execution state passed via [Zone] from `FirebaseSqlBuilderImpl` to
/// [FirebaseSqlHttpClient], isolating concurrent builder executions on the
/// same client.
final class FirebaseSqlExecutionContext {
  final bool retryEnabled;
  final int retryCount;
  final Duration? requestTimeout;
  final Future<void>? abortSignal;
  final CountOption? countOption;
  final bool stripNulls;
  final bool useHeadMethod;

  int? lastStatusCode;
  String? lastReasonPhrase;
  String? lastErrorBody;
  Map<String, String>? lastResponseHeaders;

  FirebaseSqlExecutionContext({
    this.retryEnabled = true,
    this.retryCount = 3,
    this.requestTimeout,
    this.abortSignal,
    this.countOption,
    this.stripNulls = false,
    this.useHeadMethod = false,
  });
}

extension FirebaseSqlExecutionContextZone on Zone {
  FirebaseSqlExecutionContext? get executionContext =>
      this[_executionContextZoneKey] as FirebaseSqlExecutionContext?;
}

Future<T> runWithExecutionContext<T>(
  FirebaseSqlExecutionContext context,
  Future<T> Function() body,
) {
  return runZoned(body, zoneValues: {_executionContextZoneKey: context});
}

typedef AuthTokenProvider = Future<String?> Function({bool forceRefresh});
typedef AppCheckTokenProvider = Future<String?> Function();

final class _AbortWatcher {
  bool _aborted = false;
  final Future<void>? future;

  bool get isAborted => _aborted;

  _AbortWatcher(this.future) {
    final signal = future;
    if (signal != null) {
      signal.then(
        (_) {
          _aborted = true;
        },
        onError: (_, _) {
          _aborted = true;
        },
      );
    }
  }
}

/// HTTP transport wrapper implementing Firebase Auth/App Check token injection,
/// forbidden header stripping, `401` token refresh-and-retry, exponential
/// backoff, client termination aborting, and raw response capture.
final class FirebaseSqlHttpClient extends BaseClient {
  final Client _innerClient;
  final bool _ownsInnerClient;
  final String _appId;
  final AuthTokenProvider _authTokenProvider;
  final AppCheckTokenProvider _appCheckTokenProvider;
  final bool Function() _isTerminated;
  final Future<void> _terminationSignal;
  final Duration Function(int attempt) _retryDelay;
  bool _closed = false;

  FirebaseSqlHttpClient({
    required Client innerClient,
    required bool ownsInnerClient,
    required String appId,
    required AuthTokenProvider authTokenProvider,
    required AppCheckTokenProvider appCheckTokenProvider,
    required bool Function() isTerminated,
    required Future<void> terminationSignal,
    Duration Function(int attempt)? retryDelay,
  }) : this._internal(
         innerClient: innerClient,
         ownsInnerClient: ownsInnerClient,
         appId: appId,
         authTokenProvider: authTokenProvider,
         appCheckTokenProvider: appCheckTokenProvider,
         isTerminated: isTerminated,
         terminationSignal: terminationSignal,
         retryDelay: retryDelay ?? _defaultRetryDelay,
       );

  FirebaseSqlHttpClient._internal({
    required this._innerClient,
    required this._ownsInnerClient,
    required this._appId,
    required this._authTokenProvider,
    required this._appCheckTokenProvider,
    required this._isTerminated,
    required this._terminationSignal,
    required this._retryDelay,
  });

  static Duration _defaultRetryDelay(int attempt) =>
      Duration(seconds: math.min(math.pow(2, attempt).toInt(), 30));

  static FirebaseSqlException _terminatedException() => FirebaseSqlException(
    code: FirebaseSqlErrorCode.terminated,
    message: 'The Firebase SQL client has been terminated.',
    category: FirebaseSqlExceptionCategory.sqlClient,
  );

  @override
  Future<StreamedResponse> send(BaseRequest request) async {
    if (_isTerminated()) {
      throw _terminatedException();
    }

    final exec = Zone.current.executionContext ?? FirebaseSqlExecutionContext();
    final callerAbort = _AbortWatcher(exec.abortSignal);

    final Uint8List bodyBytes = await request.finalize().toBytes();

    if (_isTerminated()) {
      throw _terminatedException();
    }
    if (callerAbort.isAborted) {
      throw RequestAbortedException();
    }

    final method = exec.useHeadMethod ? 'HEAD' : request.method;
    final isRetryableMethod = method == 'GET' || method == 'HEAD';
    final maxRetries = (exec.retryEnabled && isRetryableMethod)
        ? exec.retryCount
        : 0;

    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      if (_isTerminated()) {
        throw _terminatedException();
      }
      if (callerAbort.isAborted) {
        throw RequestAbortedException();
      }

      final authTokenFuture = _authTokenProvider(forceRefresh: false);
      final appCheckTokenFuture = _appCheckTokenProvider();
      final String? authToken;
      try {
        authToken = await _raceWithSignals(authTokenFuture, callerAbort);
      } catch (_) {
        appCheckTokenFuture.ignore();
        rethrow;
      }
      final appCheckToken = await _raceWithSignals(
        appCheckTokenFuture,
        callerAbort,
      );

      if (_isTerminated()) {
        throw _terminatedException();
      }
      if (callerAbort.isAborted) {
        throw RequestAbortedException();
      }

      final attemptHeaders = _buildAttemptHeaders(
        originalHeaders: request.headers,
        authToken: authToken,
        appCheckToken: appCheckToken,
        countOption: exec.countOption,
        stripNulls: exec.stripNulls,
        retryAttempt: attempt,
      );

      final attemptAbort = Completer<void>();
      var timedOut = false;
      Timer? timeoutTimer;

      unawaited(
        _terminationSignal.then(
          (_) {
            if (!attemptAbort.isCompleted) {
              attemptAbort.complete();
            }
          },
          onError: (_, _) {
            if (!attemptAbort.isCompleted) {
              attemptAbort.complete();
            }
          },
        ),
      );
      unawaited(
        callerAbort.future?.then(
          (_) {
            if (!attemptAbort.isCompleted) {
              attemptAbort.complete();
            }
          },
          onError: (_, _) {
            if (!attemptAbort.isCompleted) {
              attemptAbort.complete();
            }
          },
        ),
      );

      final requestTimeout = exec.requestTimeout;
      if (requestTimeout != null) {
        timeoutTimer = Timer(requestTimeout, () {
          timedOut = true;
          if (!attemptAbort.isCompleted) {
            attemptAbort.complete();
          }
        });
      }

      try {
        final freshRequest = _buildRequest(
          method: method,
          url: request.url,
          headers: attemptHeaders,
          bodyBytes: bodyBytes,
          abortTrigger: attemptAbort.future,
        );

        var response = await _sendAttempt(
          freshRequest,
          attemptAbort.future,
          callerAbort,
          timedOutCheck: () => timedOut,
        );

        if (_isTerminated()) {
          unawaited(response.stream.drain<void>().catchError((_) {}));
          throw _terminatedException();
        }

        if (response.statusCode == 401 &&
            authToken != null &&
            authToken.isNotEmpty) {
          response = await _refreshAuthAndRetry(
            originalResponse: response,
            method: method,
            url: request.url,
            baseHeaders: attemptHeaders,
            bodyBytes: bodyBytes,
            currentToken: authToken,
            attemptAbort: attemptAbort.future,
            callerAbort: callerAbort,
            timedOutCheck: () => timedOut,
          );
        }

        if ((response.statusCode == 503 || response.statusCode == 520) &&
            attempt < maxRetries) {
          unawaited(response.stream.drain<void>().catchError((_) {}));
          await _cancellableDelay(_retryDelay(attempt), callerAbort);
          continue;
        }

        exec.lastStatusCode = response.statusCode;
        exec.lastReasonPhrase = response.reasonPhrase;
        exec.lastResponseHeaders = response.headers;

        if (response.statusCode < 200 || response.statusCode >= 300) {
          final errorBytes = await response.stream.toBytes();
          exec.lastErrorBody = utf8.decode(errorBytes, allowMalformed: true);
          return StreamedResponse(
            Stream.value(errorBytes),
            response.statusCode,
            headers: response.headers,
            reasonPhrase: response.reasonPhrase,
            request: response.request ?? freshRequest,
          );
        }

        if (response.request == null) {
          return StreamedResponse(
            response.stream,
            response.statusCode,
            contentLength: response.contentLength,
            headers: response.headers,
            reasonPhrase: response.reasonPhrase,
            isRedirect: response.isRedirect,
            persistentConnection: response.persistentConnection,
            request: freshRequest,
          );
        }

        return response;
      } on FirebaseSqlException {
        rethrow;
      } on RequestAbortedException {
        if (_isTerminated()) {
          throw _terminatedException();
        }
        if (timedOut && !callerAbort.isAborted) {
          if (attempt < maxRetries) {
            await _cancellableDelay(_retryDelay(attempt), callerAbort);
            continue;
          }
          throw TimeoutException('Request timed out', requestTimeout);
        }
        rethrow;
      } on TimeoutException {
        if (_isTerminated()) {
          throw _terminatedException();
        }
        if (callerAbort.isAborted) {
          throw RequestAbortedException();
        }
        if (attempt < maxRetries) {
          await _cancellableDelay(_retryDelay(attempt), callerAbort);
          continue;
        }
        rethrow;
      } on Exception {
        if (_isTerminated()) {
          throw _terminatedException();
        }
        if (callerAbort.isAborted) {
          throw RequestAbortedException();
        }
        if (attempt == maxRetries) {
          rethrow;
        }
        await _cancellableDelay(_retryDelay(attempt), callerAbort);
      } finally {
        timeoutTimer?.cancel();
      }
    }

    throw StateError('unreachable');
  }

  Future<StreamedResponse> _sendAttempt(
    AbortableRequest request,
    Future<void> attemptAbort,
    _AbortWatcher callerAbort, {
    required bool Function() timedOutCheck,
  }) {
    final completer = Completer<StreamedResponse>();

    unawaited(
      attemptAbort.then(
        (_) {
          if (!completer.isCompleted) {
            if (_isTerminated()) {
              completer.completeError(
                _terminatedException(),
                StackTrace.current,
              );
            } else {
              completer.completeError(
                RequestAbortedException(),
                StackTrace.current,
              );
            }
          }
        },
        onError: (_, _) {
          if (!completer.isCompleted) {
            completer.completeError(
              _isTerminated()
                  ? _terminatedException()
                  : RequestAbortedException(),
              StackTrace.current,
            );
          }
        },
      ),
    );

    _innerClient
        .send(request)
        .then(
          (response) {
            if (_isTerminated()) {
              unawaited(response.stream.drain<void>().catchError((_) {}));
              if (!completer.isCompleted) {
                completer.completeError(
                  _terminatedException(),
                  StackTrace.current,
                );
              }
              return;
            }
            if (callerAbort.isAborted || timedOutCheck()) {
              unawaited(response.stream.drain<void>().catchError((_) {}));
              if (!completer.isCompleted) {
                completer.completeError(
                  RequestAbortedException(),
                  StackTrace.current,
                );
              }
              return;
            }
            if (!completer.isCompleted) {
              completer.complete(response);
            } else {
              unawaited(response.stream.drain<void>().catchError((_) {}));
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!completer.isCompleted) {
              completer.completeError(error, stackTrace);
            }
          },
        );

    return completer.future;
  }

  Future<StreamedResponse> _refreshAuthAndRetry({
    required StreamedResponse originalResponse,
    required String method,
    required Uri url,
    required Map<String, String> baseHeaders,
    required Uint8List bodyBytes,
    required String currentToken,
    required Future<void> attemptAbort,
    required _AbortWatcher callerAbort,
    required bool Function() timedOutCheck,
  }) async {
    if (_isTerminated()) {
      unawaited(originalResponse.stream.drain<void>().catchError((_) {}));
      throw _terminatedException();
    }
    if (callerAbort.isAborted || timedOutCheck()) {
      unawaited(originalResponse.stream.drain<void>().catchError((_) {}));
      throw RequestAbortedException();
    }

    String? refreshedToken;
    try {
      refreshedToken = await _raceWithSignals(
        _authTokenProvider(forceRefresh: false),
        callerAbort,
      );
    } on FirebaseSqlException {
      unawaited(originalResponse.stream.drain<void>().catchError((_) {}));
      rethrow;
    } on RequestAbortedException {
      unawaited(originalResponse.stream.drain<void>().catchError((_) {}));
      rethrow;
    } catch (_) {
      refreshedToken = null;
    }

    if (_isTerminated()) {
      unawaited(originalResponse.stream.drain<void>().catchError((_) {}));
      throw _terminatedException();
    }
    if (callerAbort.isAborted || timedOutCheck()) {
      unawaited(originalResponse.stream.drain<void>().catchError((_) {}));
      throw RequestAbortedException();
    }

    if (refreshedToken == null ||
        refreshedToken.isEmpty ||
        refreshedToken == currentToken) {
      try {
        refreshedToken = await _raceWithSignals(
          _authTokenProvider(forceRefresh: true),
          callerAbort,
        );
      } on FirebaseSqlException {
        unawaited(originalResponse.stream.drain<void>().catchError((_) {}));
        rethrow;
      } on RequestAbortedException {
        unawaited(originalResponse.stream.drain<void>().catchError((_) {}));
        rethrow;
      } catch (_) {
        refreshedToken = null;
      }
    }

    if (_isTerminated()) {
      unawaited(originalResponse.stream.drain<void>().catchError((_) {}));
      throw _terminatedException();
    }
    if (callerAbort.isAborted || timedOutCheck()) {
      unawaited(originalResponse.stream.drain<void>().catchError((_) {}));
      throw RequestAbortedException();
    }

    if (refreshedToken == null ||
        refreshedToken.isEmpty ||
        refreshedToken == currentToken) {
      return originalResponse;
    }

    final initialUid = getAuthUidFromToken(currentToken);
    final refreshedUid = getAuthUidFromToken(refreshedToken);
    if (initialUid != null && refreshedUid != initialUid) {
      return originalResponse;
    }

    unawaited(originalResponse.stream.drain<void>().catchError((_) {}));

    final retryHeaders = _createHeaderMap()..addAll(baseHeaders);
    _setHeaderCaseInsensitive(
      retryHeaders,
      FirebaseSqlHeaders.authToken,
      refreshedToken,
    );

    final retryRequest = _buildRequest(
      method: method,
      url: url,
      headers: retryHeaders,
      bodyBytes: bodyBytes,
      abortTrigger: attemptAbort,
    );

    return _sendAttempt(
      retryRequest,
      attemptAbort,
      callerAbort,
      timedOutCheck: timedOutCheck,
    );
  }

  Future<T> _raceWithSignals<T>(Future<T> future, _AbortWatcher callerAbort) {
    if (_isTerminated()) {
      future.ignore();
      return Future.error(_terminatedException(), StackTrace.current);
    }
    if (callerAbort.isAborted) {
      future.ignore();
      return Future.error(RequestAbortedException(), StackTrace.current);
    }

    final completer = Completer<T>();

    unawaited(
      _terminationSignal.then(
        (_) {
          if (!completer.isCompleted) {
            completer.completeError(_terminatedException(), StackTrace.current);
          }
        },
        onError: (_, _) {
          if (!completer.isCompleted) {
            completer.completeError(_terminatedException(), StackTrace.current);
          }
        },
      ),
    );

    unawaited(
      callerAbort.future?.then(
        (_) {
          if (!completer.isCompleted) {
            completer.completeError(
              RequestAbortedException(),
              StackTrace.current,
            );
          }
        },
        onError: (_, _) {
          if (!completer.isCompleted) {
            completer.completeError(
              RequestAbortedException(),
              StackTrace.current,
            );
          }
        },
      ),
    );

    future.then(
      (value) {
        if (!completer.isCompleted) {
          if (_isTerminated()) {
            completer.completeError(_terminatedException(), StackTrace.current);
          } else if (callerAbort.isAborted) {
            completer.completeError(
              RequestAbortedException(),
              StackTrace.current,
            );
          } else {
            completer.complete(value);
          }
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!completer.isCompleted) {
          if (_isTerminated()) {
            completer.completeError(_terminatedException(), StackTrace.current);
          } else if (callerAbort.isAborted) {
            completer.completeError(
              RequestAbortedException(),
              StackTrace.current,
            );
          } else {
            completer.completeError(error, stackTrace);
          }
        }
      },
    );

    return completer.future;
  }

  Future<void> _cancellableDelay(
    Duration delay,
    _AbortWatcher callerAbort,
  ) async {
    if (_isTerminated()) {
      throw _terminatedException();
    }
    if (callerAbort.isAborted) {
      throw RequestAbortedException();
    }
    if (delay <= Duration.zero) {
      return;
    }

    final completer = Completer<void>();
    final timer = Timer(delay, () {
      if (!completer.isCompleted) {
        completer.complete();
      }
    });

    unawaited(
      _terminationSignal.then(
        (_) {
          timer.cancel();
          if (!completer.isCompleted) {
            completer.completeError(_terminatedException(), StackTrace.current);
          }
        },
        onError: (_, _) {
          timer.cancel();
          if (!completer.isCompleted) {
            completer.completeError(_terminatedException(), StackTrace.current);
          }
        },
      ),
    );

    unawaited(
      callerAbort.future?.then(
        (_) {
          timer.cancel();
          if (!completer.isCompleted) {
            completer.completeError(
              RequestAbortedException(),
              StackTrace.current,
            );
          }
        },
        onError: (_, _) {
          timer.cancel();
          if (!completer.isCompleted) {
            completer.completeError(
              RequestAbortedException(),
              StackTrace.current,
            );
          }
        },
      ),
    );

    return completer.future;
  }

  AbortableRequest _buildRequest({
    required String method,
    required Uri url,
    required Map<String, String> headers,
    required Uint8List bodyBytes,
    required Future<void> abortTrigger,
  }) {
    final req = AbortableRequest(method, url, abortTrigger: abortTrigger);
    req.headers.addAll(headers);
    if (bodyBytes.isNotEmpty) {
      req.bodyBytes = bodyBytes;
    }
    return req;
  }

  Map<String, String> _buildAttemptHeaders({
    required Map<String, String> originalHeaders,
    required String? authToken,
    required String? appCheckToken,
    required CountOption? countOption,
    required bool stripNulls,
    required int retryAttempt,
  }) {
    final headers = _createHeaderMap();
    for (final entry in originalHeaders.entries) {
      _setHeaderCaseInsensitive(headers, entry.key, entry.value);
    }

    FirebaseSqlHeaders.forbidden.forEach(headers.remove);

    if (authToken != null && authToken.isNotEmpty) {
      _setHeaderCaseInsensitive(
        headers,
        FirebaseSqlHeaders.authToken,
        authToken,
      );
    } else {
      headers.remove(FirebaseSqlHeaders.authToken);
    }

    if (appCheckToken != null && appCheckToken.isNotEmpty) {
      _setHeaderCaseInsensitive(
        headers,
        FirebaseSqlHeaders.appCheck,
        appCheckToken,
      );
    } else {
      headers.remove(FirebaseSqlHeaders.appCheck);
    }

    _setHeaderCaseInsensitive(
      headers,
      FirebaseSqlHeaders.googApiClient,
      FirebaseSqlHeaders.googApiClientValue,
    );
    _setHeaderCaseInsensitive(
      headers,
      FirebaseSqlHeaders.clientVersion,
      FirebaseSqlHeaders.clientVersionValue,
    );
    if (_appId.isNotEmpty) {
      _setHeaderCaseInsensitive(headers, FirebaseSqlHeaders.gmpId, _appId);
    } else {
      headers.remove(FirebaseSqlHeaders.gmpId);
    }

    if (countOption != null) {
      _mergePreferCount(headers, countOption);
    }

    if (stripNulls) {
      _applyStripNulls(headers);
    }

    if (retryAttempt > 0) {
      _setHeaderCaseInsensitive(headers, 'x-retry-count', '$retryAttempt');
    } else {
      headers.remove('x-retry-count');
    }

    return headers;
  }

  static void _mergePreferCount(
    Map<String, String> headers,
    CountOption countOption,
  ) {
    final existing = _getHeaderCaseInsensitive(headers, 'Prefer');
    final trimmed = existing?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      _setHeaderCaseInsensitive(headers, 'Prefer', 'count=${countOption.name}');
    } else if (!trimmed.contains('count=')) {
      _setHeaderCaseInsensitive(
        headers,
        'Prefer',
        '$trimmed,count=${countOption.name}',
      );
    }
  }

  static void _applyStripNulls(Map<String, String> headers) {
    final existing = _getHeaderCaseInsensitive(headers, 'Accept')?.trim();
    final String? upgraded;
    if (existing == null || existing.isEmpty) {
      upgraded = 'application/vnd.pgrst.array+json;nulls=stripped';
    } else {
      final separator = existing.indexOf(';');
      final mediaType =
          (separator == -1 ? existing : existing.substring(0, separator))
              .trim();
      final parameters = separator == -1 ? '' : existing.substring(separator);
      if (parameters.contains('nulls=stripped')) {
        return;
      }
      upgraded = switch (mediaType) {
        'application/json' || 'application/vnd.pgrst.array+json' =>
          'application/vnd.pgrst.array+json$parameters;nulls=stripped',
        'application/vnd.pgrst.object+json' =>
          'application/vnd.pgrst.object+json$parameters;nulls=stripped',
        _ => null,
      };
    }

    if (upgraded != null) {
      _setHeaderCaseInsensitive(headers, 'Accept', upgraded);
    }
  }

  static Map<String, String> _createHeaderMap() =>
      LinkedHashMap<String, String>(
        equals: (a, b) => a.toLowerCase() == b.toLowerCase(),
        hashCode: (k) => k.toLowerCase().hashCode,
      );

  static void _setHeaderCaseInsensitive(
    Map<String, String> headers,
    String key,
    String value,
  ) {
    headers.remove(key);
    headers[key] = value;
  }

  static String? _getHeaderCaseInsensitive(
    Map<String, String> headers,
    String key,
  ) {
    final target = key.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == target) {
        return entry.value;
      }
    }
    return null;
  }

  @override
  void close() {
    if (_closed) {
      return;
    }
    _closed = true;
    if (_ownsInnerClient) {
      _innerClient.close();
    }
  }
}
