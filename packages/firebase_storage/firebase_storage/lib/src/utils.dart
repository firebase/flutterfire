// ignore_for_file: require_trailing_commas
// Copyright 2020, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

/// Returns a bucket from a given `gs://` URL.
String bucketFromGoogleStorageUrl(String url) {
  assert(url.startsWith('gs://'));
  int stopIndex = url.indexOf('/', 5);
  int stop = stopIndex == -1 ? url.length : stopIndex;
  return url.substring(5, stop);
}

/// Returns a path from a given `gs://` URL.
///
/// If no path exists, the root path will be returned.
String pathFromGoogleStorageUrl(String url) {
  assert(url.startsWith('gs://'));
  int stopIndex = url.indexOf('/', 5);
  if (stopIndex == -1) return '/';
  return url.substring(stopIndex + 1, url.length);
}

const String _cloudStorageHost =
    '(?:storage.googleapis.com|storage.cloud.google.com)';
const String _bucketDomain = r'([A-Za-z0-9.\-_]+)';
const String _version = 'v[A-Za-z0-9_]+';
const String _firebaseStoragePath = r'(/([^?#]*).*)?$';
// Matches the implementation in the Web SDK:
// https://github.com/firebase/firebase-js-sdk/blob/main/packages/storage/src/implementation/location.ts#L101
const String _cloudStoragePath = '([^?#]*)';
const String _optionalPort = r'(?::\d+)?';

/// Returns a path from a given `http://` or `https://` URL.
///
/// If url fails to parse, null is returned
/// If no path exists, the root path will be returned.
Map<String, String?>? partsFromHttpUrl(String url) {
  assert(url.startsWith('http'));
  // Match the URL as it was given, so that an encoded `#` or `?` in an object
  // name is not mistaken for the end of the path.
  var parts = _matchHttpUrl(url);
  if (parts == null) {
    // The whole URL may have been encoded, including its separators.
    final decodedUrl = _decode(url);
    parts = decodedUrl == null ? null : _matchHttpUrl(decodedUrl);
  }

  final path = parts?['path'];
  if (parts == null || path == null) {
    return parts;
  }
  final decodedPath = _decode(path);
  return decodedPath == null ? null : {...parts, 'path': decodedPath};
}

Map<String, String?>? _matchHttpUrl(String url) {
  // The Storage emulator advertises whatever host it was given, including
  // 127.0.0.1 and LAN addresses, so the download route is matched by path.
  RegExp firebaseStorageRegExp = RegExp(
    '^https?://[^/]+/$_version/b/$_bucketDomain/o$_firebaseStoragePath',
    caseSensitive: false,
  );

  RegExpMatch? match = firebaseStorageRegExp.firstMatch(url);
  if (match != null) {
    return {'bucket': match.group(1), 'path': match.group(3)};
  }

  RegExp cloudStorageRegExp = RegExp(
    '^https?://$_cloudStorageHost$_optionalPort/$_bucketDomain/$_cloudStoragePath',
    caseSensitive: false,
  );

  match = cloudStorageRegExp.firstMatch(url);
  if (match == null) {
    return null;
  }

  return {'bucket': match.group(1), 'path': match.group(2)};
}

String? _decode(String value) {
  try {
    return Uri.decodeFull(value);
  } catch (_) {
    return null;
  }
}
