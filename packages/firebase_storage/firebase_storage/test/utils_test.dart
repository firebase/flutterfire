// ignore_for_file: require_trailing_commas
// Copyright 2020, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:firebase_storage/src/utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('bucketFromGoogleStorageUrl()', () {
    test('returns bucket from specified url', () {
      String url = 'gs://test-bucket/foo/bar';

      final result = bucketFromGoogleStorageUrl(url);

      expect(result, 'test-bucket');
    });
  });

  group('pathFromGoogleStorageUrl()', () {
    test('returns path from specified url', () {
      String url = 'gs://test-bucket/foo/bar';

      final result = pathFromGoogleStorageUrl(url);

      expect(result, 'foo/bar');
    });

    test('returns root path if no path exists ', () {
      String url = 'gs://test-bucket';

      final result = pathFromGoogleStorageUrl(url);

      expect(result, '/');
    });
  });

  group('partsFromHttpUrl()', () {
    test('returns null if url is invalid', () {
      String url = 'http://invalid-url';

      final result = partsFromHttpUrl(url);

      expect(result, isNull);
    });

    test('parses a http url', () {
      String url =
          'http://firebasestorage.googleapis.com/v0/b/valid-url.appspot.com/o/path';

      final result = partsFromHttpUrl(url);

      expect(result?['bucket'], 'valid-url.appspot.com');
      expect(result?['path'], 'path');
    });

    test('parses a https url with host "firebasestorage.googleapis.com"', () {
      String url =
          'https://firebasestorage.googleapis.com/v0/b/valid-url.appspot.com/o/path';

      final result = partsFromHttpUrl(url);

      expect(result?['bucket'], 'valid-url.appspot.com');
      expect(result?['path'], 'path');
    });

    test('parses a https url with host "storage.cloud.google.com"', () {
      String url =
          'https://storage.cloud.google.com/valid-url.appspot.com/path/to/file';

      final result = partsFromHttpUrl(url);

      expect(result?['bucket'], 'valid-url.appspot.com');
      expect(result?['path'], 'path/to/file');
    });

    test('parses a encoded https url', () {
      String url =
          'https%3A%2F%2Ffirebasestorage.googleapis.com%2Fv0%2Fb%2Freact-native-firebase-testing.appspot.com%2Fo%2F1mbTestFile.gif%3Falt%3Dmedia';

      final result = partsFromHttpUrl(url);

      expect(result?['bucket'], 'react-native-firebase-testing.appspot.com');
      expect(result?['path'], '1mbTestFile.gif');
    });

    test('keeps reserved characters that are encoded in the object name', () {
      for (final name in [
        'report #1.pdf',
        'what?.txt',
        'docs/C# notes.md',
        '100%.png',
        'a%20b.txt',
        'a%23b.txt',
      ]) {
        final encodedName = Uri.encodeComponent(name);

        final firebaseUrl = partsFromHttpUrl(
          'https://firebasestorage.googleapis.com/v0/b/valid-url.appspot.com/o/$encodedName?alt=media&token=abc',
        );
        expect(firebaseUrl?['bucket'], 'valid-url.appspot.com');
        expect(firebaseUrl?['path'], name);

        final cloudStorageUrl = partsFromHttpUrl(
          'https://storage.googleapis.com/valid-url.appspot.com/$encodedName?foo=bar',
        );
        expect(cloudStorageUrl?['bucket'], 'valid-url.appspot.com');
        expect(cloudStorageUrl?['path'], name);

        // The same URL, encoded once more as a whole.
        final encodedUrl = partsFromHttpUrl(
          Uri.encodeComponent(
            'https://firebasestorage.googleapis.com/v0/b/valid-url.appspot.com/o/$encodedName?alt=media&token=abc',
          ),
        );
        expect(encodedUrl?['bucket'], 'valid-url.appspot.com');
        expect(encodedUrl?['path'], name);
      }
    });

    test('returns null if the path is not valid percent-encoding', () {
      expect(
        partsFromHttpUrl(
          'https://firebasestorage.googleapis.com/v0/b/valid-url.appspot.com/o/100%.png',
        ),
        isNull,
      );
    });

    test('parses a un-encoded https url with special characters', () {
      String url =
          'https://firebasestorage.googleapis.com/v0/b/valid-url.appspot.com/o/foo+bar/file with  spaces .png?alt=media';

      final result = partsFromHttpUrl(url);

      expect(result?['bucket'], 'valid-url.appspot.com');
      expect(result?['path'], 'foo+bar/file with  spaces .png');
    });

    test('parses a https url with query param', () {
      String url =
          'https://storage.cloud.google.com/valid-url.appspot.com/path/to/foo_bar.jpg?foo=bar';

      final result = partsFromHttpUrl(url);

      expect(result?['bucket'], 'valid-url.appspot.com');
      expect(result?['path'], 'path/to/foo_bar.jpg');
    });

    test(
      'parses HTTP URL correctly when using Android emulator localhost (10.0.2.2)',
      () {
        const androidLocalhost = '10.0.2.2';

        final result = partsFromHttpUrl(
          'http://$androidLocalhost:9199/v0/b/myapp.appspot.com/o/path/to/foo_bar.jpg',
        );

        expect(
          result,
          isNotNull,
          reason:
              'partsFromHttpUrl should not return null for Android localhost URLs',
        );
        expect(result?['bucket'], 'myapp.appspot.com');
        expect(result?['path'], 'path/to/foo_bar.jpg');
      },
    );

    test('parses HTTP URL correctly when using localhost', () {
      final result = partsFromHttpUrl(
        'http://localhost:9199/v0/b/myapp.appspot.com/o/path/to/foo_bar.jpg',
      );

      expect(
        result,
        isNotNull,
        reason: 'partsFromHttpUrl should not return null for localhost URLs',
      );
      expect(result?['bucket'], 'myapp.appspot.com');
      expect(result?['path'], 'path/to/foo_bar.jpg');
    });

    test('parses a Storage emulator download URL on 127.0.0.1', () {
      final result = partsFromHttpUrl(
        'http://127.0.0.1:9199/v0/b/demo-18988.appspot.com/o/photos%2Fhello%20world.txt?alt=media&token=d521a7a8-b252-4979-973f-88c8132e7ab7',
      );

      expect(
        result,
        isNotNull,
        reason:
            'partsFromHttpUrl should not return null for 127.0.0.1 emulator download URLs',
      );
      expect(result?['bucket'], 'demo-18988.appspot.com');
      expect(result?['path'], 'photos/hello world.txt');
    });

    test('parses an https Storage emulator download URL', () {
      final result = partsFromHttpUrl(
        'https://127.0.0.1:9199/v0/b/myapp.appspot.com/o/path/to/foo_bar.jpg',
      );

      expect(result?['bucket'], 'myapp.appspot.com');
      expect(result?['path'], 'path/to/foo_bar.jpg');
    });

    test('parses a Storage emulator download URL on a LAN address', () {
      final result = partsFromHttpUrl(
        'http://192.168.1.20:9199/v0/b/myapp.appspot.com/o/path/to/foo_bar.jpg',
      );

      expect(result?['bucket'], 'myapp.appspot.com');
      expect(result?['path'], 'path/to/foo_bar.jpg');
    });

    test('parses a Storage emulator download URL on IPv6 localhost', () {
      final result = partsFromHttpUrl(
        'http://[::1]:9199/v0/b/myapp.appspot.com/o/path/to/foo_bar.jpg',
      );

      expect(result?['bucket'], 'myapp.appspot.com');
      expect(result?['path'], 'path/to/foo_bar.jpg');
    });

    // TODO(helenaford): regexp can't handle no paths
    // test('sets path to default if null', () {
    //   String url =
    //       'https://firebasestorage.googleapis.com/v0/b/valid-url.appspot.com';

    //   final result = partsFromHttpUrl(url);

    //   expect(result, isA<Map<String, String>>());
    //   expect(result['bucket'], 'valid-url.appspot.com');
    //   expect(result['path'], '/');
    // });
  });
}
