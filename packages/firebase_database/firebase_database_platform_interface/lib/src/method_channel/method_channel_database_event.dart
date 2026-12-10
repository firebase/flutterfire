// Copyright 2021 The Chromium Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:firebase_database_platform_interface/firebase_database_platform_interface.dart';

import 'method_channel_data_snapshot.dart';

class MethodChannelDatabaseEvent extends DatabaseEventPlatform {
  MethodChannelDatabaseEvent(this._ref, this._data) : super(_data);

  DatabaseReferencePlatform _ref;

  Map<String, dynamic> _data;

  @override
  DataSnapshotPlatform get snapshot {
    final snapshot = Map<String, dynamic>.from(_data['snapshot']);
    // Child events carry a child of the queried location, not the location.
    final ref = type == DatabaseEventType.value
        ? _ref
        : _ref.child(snapshot['key']);
    return MethodChannelDataSnapshot(ref, snapshot);
  }
}
