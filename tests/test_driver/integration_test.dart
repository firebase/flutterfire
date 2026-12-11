// Copyright 2022, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

// This is a CLI program run by `flutter drive`; printing is its interface.
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

/// Shared `flutter drive` entrypoint for FlutterFire web e2e suites.
///
/// Verdicts and exit codes come natively from [integrationDriver] (populated
/// via `reportTestResultsToDriver`); this wrapper additionally drains the
/// WebDriver browser console so assertion messages and `[E]` lines appear in CI
/// logs under `-d web-server`, including when the driver never got a result
/// from the app (startup crash, connection failure, timeout).
Future<void> main() async {
  try {
    await integrationDriver(
      writeResponseOnFailure: true,
      responseDataCallback: (Map<String, dynamic>? data) async {
        await _printBrowserConsole();
        await writeResponseData(data);
      },
    );
  } catch (_) {
    // integrationDriver exits the process on both verdicts, so this only runs
    // when connecting to the app or requesting its result failed.
    await _printBrowserConsole();
    rethrow;
  }
}

const Duration _webDriverTimeout = Duration(seconds: 30);

/// Query-string and token values that must not reach public CI logs: the live
/// tier runs with real project credentials and chromedriver logs failed
/// fetches with their full URL.
final RegExp _secretValue = RegExp(
  r'([?&](?:key|access_token|id_token|refresh_token|oobCode)=)[^&\s"]+',
);
final RegExp _secretField = RegExp(
  r'("(?:idToken|refreshToken|accessToken|oauthAccessToken)"\s*:\s*")[^"]+',
);

Future<void> _printBrowserConsole() async {
  final sessionId = Platform.environment['DRIVER_SESSION_ID'];
  final sessionUri = Platform.environment['DRIVER_SESSION_URI'];
  if (sessionId == null || sessionUri == null) {
    return;
  }
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    // chromedriver rejects chunked request bodies, so set Content-Length.
    final body = utf8.encode(jsonEncode(<String, String>{'type': 'browser'}));
    final request = await client
        .postUrl(Uri.parse(sessionUri).resolve('session/$sessionId/se/log'))
        .timeout(_webDriverTimeout);
    request.headers.contentType = ContentType.json;
    request.headers.contentLength = body.length;
    request.add(body);
    final response = await request.close().timeout(_webDriverTimeout);
    final decoded = jsonDecode(
      await response.transform(utf8.decoder).join().timeout(_webDriverTimeout),
    );
    final entries =
        ((decoded as Map<dynamic, dynamic>)['value'] as List<dynamic>?) ??
        const <dynamic>[];
    print('===== browser console (${entries.length} entries) =====');
    for (final entry in entries.cast<Map<dynamic, dynamic>>()) {
      print(
        '[${entry['level']}] ${_redact(_consoleText('${entry['message']}'))}',
      );
    }
    print('===== end of browser console =====');
  } catch (error) {
    print('Could not read the browser console: $error');
  } finally {
    client.close(force: true);
  }
}

String _redact(String text) => text
    .replaceAllMapped(_secretValue, (m) => '${m[1]}<redacted>')
    .replaceAllMapped(_secretField, (m) => '${m[1]}<redacted>');

String _consoleText(String message) {
  final match = RegExp(r'^\S+ \d+:\d+ (.*)$', dotAll: true).firstMatch(message);
  final text = match?.group(1) ?? message;
  if (text.length >= 2 && text.startsWith('"') && text.endsWith('"')) {
    try {
      return jsonDecode(text) as String;
    } on FormatException {
      return text;
    }
  }
  return text;
}
