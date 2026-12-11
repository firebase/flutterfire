// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/common.dart' show Failure, Response;

void main() {
  test(
    'marks failing plain test() as Failure in binding.results and fails allTestsPassed',
    () async {
      final decoded = await _runBindingProbe('''
  group('suite', () {
    test('passing plain test', () {
      expect(1, 1);
    });

    test('failing plain test', () {
      expect(1, 2);
    });
  });
''');

      expect(decoded['allTestsPassed'], isFalse);
      expect(decoded['failures'], contains('suite failing plain test'));
      expect(decoded['failures'], isNot(contains('suite passing plain test')));
    },
  );

  test('marks suite with zero executed tests as Failure', () async {
    final decoded = await _runBindingProbe('''
  test('skipped test', () {
    expect(1, 1);
  }, skip: 'intentionally skipped');
''');

    expect(decoded['allTestsPassed'], isFalse);
    expect(decoded['failures'], contains('(suite)'));
  });

  test(
    'driver forwards WebDriver browser console and exits 1 on failure',
    () async {
      final tempDir = Directory.systemTemp.createTempSync('ff_driver_test_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final seLogContentLengths = <int>[];
      final appResponseJson = Response.someTestsFailed(<Failure>[
        Failure('suite failing plain test', 'Test failed'),
      ]).toJson();
      final driverPayload = jsonEncode(<String, Object?>{
        'isError': false,
        'response': <String, String>{'message': appResponseJson},
      });

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      server.listen((HttpRequest req) async {
        final bodyText = await utf8.decoder.bind(req).join();
        req.response.headers.contentType = ContentType.json;
        final path = req.uri.path;
        if (path.endsWith('/se/log')) {
          seLogContentLengths.add(req.headers.contentLength);
          req.response.write(
            jsonEncode(<String, Object?>{
              'value': <Map<String, String>>[
                <String, String>{
                  'level': 'INFO',
                  'message':
                      'http://localhost:8080/main.dart.js 1:2 '
                      '"00:00 +1 -1: suite failing plain test [E]"',
                },
                <String, String>{
                  'level': 'SEVERE',
                  'message':
                      'https://identitytoolkit.googleapis.com/v1/accounts:'
                      'signUp?key=AIzaSyFAKE-not-a-real-key - Failed to load '
                      'resource {"idToken":"eyJhbGciOi.fake.token"}',
                },
              ],
            }),
          );
        } else if (path.endsWith('/execute/sync') ||
            path.endsWith('/execute')) {
          final decoded = jsonDecode(bodyText) as Map<String, dynamic>;
          final script = '${decoded['script']}';
          if (script.contains(r'typeof(window.$flutterDriver)')) {
            req.response.write(
              jsonEncode(<String, Object?>{'value': 'function'}),
            );
          } else if (script.contains(r'return $flutterDriverResult')) {
            req.response.write(
              jsonEncode(<String, Object?>{'value': driverPayload}),
            );
          } else {
            req.response.write(jsonEncode(<String, Object?>{'value': null}));
          }
        } else {
          req.response.write(jsonEncode(<String, Object?>{'value': null}));
        }
        await req.response.close();
      });

      final result = await Process.run(
        'dart',
        <String>['run', 'test_driver/integration_test.dart'],
        workingDirectory: Directory.current.path,
        environment: <String, String>{
          ...Platform.environment,
          'FLUTTER_WEB_TEST': 'true',
          'VM_SERVICE_URL': 'http://127.0.0.1:${server.port}/app',
          'DRIVER_SESSION_ID': 'fake-session',
          'DRIVER_SESSION_URI': 'http://127.0.0.1:${server.port}/',
          'DRIVER_SESSION_CAPABILITIES': '{}',
          'FLUTTER_TEST_OUTPUTS_DIR': tempDir.path,
        },
      );

      final output = '${result.stdout}\n${result.stderr}';
      expect(result.exitCode, 1, reason: output);
      expect(seLogContentLengths, isNotEmpty);
      expect(seLogContentLengths.first, greaterThan(0));
      expect(output, contains('Failure in method: suite failing plain test'));
      expect(output, contains('===== browser console (2 entries) ====='));
      expect(
        output,
        contains('[INFO] 00:00 +1 -1: suite failing plain test [E]'),
      );
      // Credentials in chromedriver's fetch-failure entries never reach logs.
      expect(output, contains('signUp?key=<redacted> - Failed to load'));
      expect(output, contains('"idToken":"<redacted>"'));
      expect(output, isNot(contains('AIzaSyFAKE')));
      expect(output, isNot(contains('eyJhbGciOi')));
      expect(output, isNot(contains('All tests passed.')));
    },
  );

  test('all 16 report_test_results.dart copies are identical', () {
    // The reporter must live next to each app's entrypoint: the web build
    // cannot resolve imports above the package root. Keep the copies in
    // lockstep instead of sharing a file.
    final canonical = File(
      '${Directory.current.path}/integration_test/report_test_results.dart',
    );
    // Shallow enumeration (no recursive walk through build/ or Pods/, which
    // sibling `melos run test` jobs may be writing at the same time).
    final packagesDir = Directory('${Directory.current.parent.path}/packages');
    final copies = <File>[];
    for (final product in packagesDir.listSync().whereType<Directory>()) {
      for (final package in product.listSync().whereType<Directory>()) {
        for (final app in package.listSync().whereType<Directory>()) {
          for (final rel in <String>[
            'integration_test/report_test_results.dart',
            'integration_test/pipeline/report_test_results.dart',
          ]) {
            final copy = File('${app.path}/$rel');
            if (copy.existsSync()) copies.add(copy);
          }
        }
      }
    }
    copies.sort((a, b) => a.path.compareTo(b.path));
    expect(copies, hasLength(15), reason: copies.map((f) => f.path).join('\n'));

    final expected = _withoutLicenseHeader(canonical.readAsStringSync());
    for (final copy in copies) {
      expect(
        _withoutLicenseHeader(copy.readAsStringSync()),
        expected,
        reason: '${copy.path} differs from ${canonical.path}',
      );
    }
  });
}

String _withoutLicenseHeader(String source) =>
    source.replaceFirst(RegExp(r'^(// Copyright[^\n]*\n(?://[^\n]*\n)*)'), '');

Future<Map<String, dynamic>> _runBindingProbe(String suiteBody) async {
  final probeDir = Directory(
    '${Directory.current.path}/test',
  ).createTempSync('_web_e2e_probe_');
  try {
    final probeFile = File('${probeDir.path}/probe_test.dart');
    probeFile.writeAsStringSync('''
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import '../../integration_test/report_test_results.dart';

void main() {
  late final IntegrationTestWidgetsFlutterBinding binding;
  tearDownAll(() async {
    // Registered BEFORE ensureInitialized() so LIFO tearDownAll order runs this
    // after both reportTestResultsToDriver and the binding's own tearDownAll.
    final passed = await binding.allTestsPassed.future;
    final failures = <String>[
      for (final f in binding.failureMethodsDetails) f.methodName,
    ];
    final encoded = jsonEncode(<String, Object>{
      'allTestsPassed': passed,
      'failures': failures,
    });
    // ignore: avoid_print
    print('BINDING_VERDICT:\$encoded');
  });
  binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  reportTestResultsToDriver(binding);

$suiteBody
}
''');

    final relProbePath =
        'test/${probeDir.uri.pathSegments.where((s) => s.isNotEmpty).last}'
        '/probe_test.dart';
    final result = await Process.run('flutter', <String>[
      'test',
      '--no-pub',
      '--reporter=expanded',
      relProbePath,
    ], workingDirectory: Directory.current.path);

    final combined = '${result.stdout}\n${result.stderr}';
    final match = RegExp(r'BINDING_VERDICT:(\{.*\})').firstMatch(combined);
    expect(
      match,
      isNotNull,
      reason: 'Probe did not emit BINDING_VERDICT:\n$combined',
    );
    return jsonDecode(match!.group(1)!) as Map<String, dynamic>;
  } finally {
    if (probeDir.existsSync()) {
      probeDir.deleteSync(recursive: true);
    }
  }
}
