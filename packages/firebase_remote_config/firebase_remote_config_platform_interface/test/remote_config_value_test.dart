// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:convert';

import 'package:firebase_remote_config_platform_interface/firebase_remote_config_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

RemoteConfigValue _value(String value) =>
    RemoteConfigValue(utf8.encode(value), ValueSource.valueRemote);

void main() {
  group('RemoteConfigValue.asBool', () {
    test(
      'returns true for the values the Android and web SDKs read as true',
      () {
        for (final value in [
          '1',
          'true',
          't',
          'yes',
          'y',
          'on',
          'TRUE',
          'True',
          'T',
          'YES',
          'Y',
          'ON',
        ]) {
          expect(_value(value).asBool(), isTrue, reason: value);
        }
      },
    );

    test('returns false for other values', () {
      for (final value in [
        '0',
        'false',
        'f',
        'no',
        'n',
        'off',
        '',
        '2',
        'yes please',
        'enabled',
      ]) {
        expect(_value(value).asBool(), isFalse, reason: value);
      }
    });

    test('returns the default when there is no value', () {
      expect(
        RemoteConfigValue(null, ValueSource.valueStatic).asBool(),
        RemoteConfigValue.defaultValueForBool,
      );
    });
  });
}
