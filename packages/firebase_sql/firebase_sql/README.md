# Firebase SQL for Flutter

A Flutter plugin for Firebase SQL.

To learn more about Firebase SQL, please visit the [Firebase website](https://firebase.google.com).

## Getting Started

To get started with Firebase SQL for Flutter, see the [Firebase documentation](https://firebase.google.com).

## Usage

To use this plugin, add `firebase_sql` and `firebase_core` to your `pubspec.yaml` file.

```dart
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_sql/firebase_sql.dart';

// Initialize Firebase Core
await Firebase.initializeApp();

// Access an instance with ServiceConfig
final sql = FirebaseSql.instanceFor(
  config: const ServiceConfig(
    serviceId: 'my-service',
    location: 'us-central1',
  ),
);
```

## Issues and feedback

Please file FlutterFire specific issues, bugs, or feature requests in our [issue tracker](https://github.com/firebase/flutterfire/issues/new).

Plugin issues that are not specific to FlutterFire can be filed in the [Flutter issue tracker](https://github.com/flutter/flutter/issues/new).

To contribute a change to this plugin,
please review our [contribution guide](https://github.com/firebase/flutterfire/blob/master/CONTRIBUTING.md)
and open a [pull request](https://github.com/firebase/flutterfire/pulls).
