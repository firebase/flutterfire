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

import 'package:collection/collection.dart';
import 'package:firebase_sql/firebase_sql.dart';

class ResetHelper {
  late final FirebaseSql _firebaseSql;

  late final FirebaseSqlList _users;
  late final FirebaseSqlList _channels;
  late final FirebaseSqlList _messages;
  late final FirebaseSqlList _reactions;
  late final FirebaseSqlList _addresses;

  Future<void> initialize(FirebaseSql postgrest) async {
    _firebaseSql = postgrest;
    _users = await _firebaseSql.from('users').select();
    _channels = await _firebaseSql.from('channels').select();
    _messages = await _firebaseSql.from('messages').select();
    _reactions = await _firebaseSql.from('reactions').select();
    _addresses = await _firebaseSql.from('addresses').select();
  }

  Future<void> reset([int delay = 0]) async {
    await _firebaseSql.from('addresses').delete().neq('username', 'dne');
    await _firebaseSql.from('reactions').delete().neq('emoji', 'dne');
    await _firebaseSql.from('messages').delete().neq('message', 'dne');
    await _firebaseSql.from('channels').delete().neq('slug', 'dne');
    await _firebaseSql.from('users').delete().neq('username', 'dne');
    try {
      if (delay > 0) await Future.delayed(Duration(milliseconds: delay));

      await _firebaseSql.from('users').insert(_users);

      final insertedUsers = await _firebaseSql.from('users').select();

      // Somehow the order of the users is sometimes not correct.
      // Adding the delay should solve this.
      if (!const DeepCollectionEquality().equals(insertedUsers, _users)) {
        return await reset(delay + 500);
      }
    } on FirebaseSqlException catch (exception) {
      throw 'users table was not properly reset. $exception';
    }

    try {
      await _firebaseSql.from('channels').insert(_channels);
    } on FirebaseSqlException catch (exception) {
      throw 'channels table was not properly reset. $exception';
    }
    try {
      await _firebaseSql.from('messages').insert(_messages);
    } on FirebaseSqlException catch (exception) {
      throw 'messages table was not properly reset. $exception';
    }

    try {
      await _firebaseSql.from('reactions').insert(_reactions);
    } on FirebaseSqlException catch (exception) {
      throw 'reactions table was not properly reset. $exception';
    }

    try {
      await _firebaseSql.from('addresses').insert(_addresses);
    } on FirebaseSqlException catch (exception) {
      throw 'reactions table was not properly reset. $exception';
    }
  }
}
