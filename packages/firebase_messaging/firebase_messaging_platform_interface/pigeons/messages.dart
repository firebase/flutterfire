// Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/pigeon/messages.pigeon.dart',
    dartTestOut: 'test/pigeon/test_api.dart',
    dartPackageName: 'firebase_messaging_platform_interface',
    kotlinOut:
        '../firebase_messaging/android/src/main/kotlin/io/flutter/plugins/firebase/messaging/GeneratedAndroidFirebaseMessaging.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'io.flutter.plugins.firebase.messaging',
    ),
    copyrightHeader: 'pigeons/copyright.txt',
  ),
)
class FcmAppleNotificationSound {
  FcmAppleNotificationSound({this.critical, this.name, this.volume});

  final bool? critical;
  final String? name;
  final double? volume;
}

class FcmAndroidNotification {
  FcmAndroidNotification({
    this.channelId,
    this.clickAction,
    this.color,
    this.count,
    this.imageUrl,
    this.link,
    this.priority,
    this.smallIcon,
    this.sound,
    this.ticker,
    this.tag,
    this.visibility,
  });

  final String? channelId;
  final String? clickAction;
  final String? color;
  final int? count;
  final String? imageUrl;
  final String? link;
  final int? priority;
  final String? smallIcon;
  final String? sound;
  final String? ticker;
  final String? tag;
  final int? visibility;
}

class FcmAppleNotification {
  FcmAppleNotification({
    this.badge,
    this.sound,
    this.imageUrl,
    this.subtitle,
    this.subtitleLocArgs,
    this.subtitleLocKey,
  });

  final String? badge;
  final FcmAppleNotificationSound? sound;
  final String? imageUrl;
  final String? subtitle;
  final List<String?>? subtitleLocArgs;
  final String? subtitleLocKey;
}

class FcmWebNotification {
  FcmWebNotification({this.analyticsLabel, this.image, this.link});

  final String? analyticsLabel;
  final String? image;
  final String? link;
}

class FcmRemoteNotification {
  FcmRemoteNotification({
    this.android,
    this.apple,
    this.web,
    this.title,
    this.titleLocArgs,
    this.titleLocKey,
    this.body,
    this.bodyLocArgs,
    this.bodyLocKey,
  });

  final FcmAndroidNotification? android;
  final FcmAppleNotification? apple;
  final FcmWebNotification? web;
  final String? title;
  final List<String?>? titleLocArgs;
  final String? titleLocKey;
  final String? body;
  final List<String?>? bodyLocArgs;
  final String? bodyLocKey;
}

class FcmRemoteMessage {
  FcmRemoteMessage({
    this.senderId,
    this.category,
    this.actionIdentifier,
    this.collapseKey,
    this.contentAvailable,
    this.data,
    this.from,
    this.messageId,
    this.messageType,
    this.mutableContent,
    this.notification,
    this.sentTime,
    this.threadId,
    this.ttl,
  });

  final String? senderId;
  final String? category;
  final String? actionIdentifier;
  final String? collapseKey;
  final bool? contentAvailable;
  final Map<String?, String?>? data;
  final String? from;
  final String? messageId;
  final String? messageType;
  final bool? mutableContent;
  final FcmRemoteNotification? notification;
  final int? sentTime;
  final String? threadId;
  final int? ttl;
}

class FcmNotificationSettings {
  FcmNotificationSettings({
    this.authorizationStatus,
    this.timeSensitive,
    this.criticalAlert,
    this.alert,
    this.announcement,
    this.badge,
    this.carPlay,
    this.lockScreen,
    this.notificationCenter,
    this.showPreviews,
    this.sound,
    this.providesAppNotificationSettings,
  });

  final int? authorizationStatus;
  final int? timeSensitive;
  final int? criticalAlert;
  final int? alert;
  final int? announcement;
  final int? badge;
  final int? carPlay;
  final int? lockScreen;
  final int? notificationCenter;
  final int? showPreviews;
  final int? sound;
  final int? providesAppNotificationSettings;
}

@HostApi(dartHostTestHandler: 'TestFirebaseMessagingHostApi')
abstract class FirebaseMessagingHostApi {
  @async
  FcmRemoteMessage? getInitialMessage(String appName);

  @async
  void deleteToken(String appName);

  @async
  String? getToken(String appName);

  @async
  void register(String appName);

  @async
  void unregister(String appName);

  @async
  FcmNotificationSettings getNotificationSettings(String appName);

  @async
  FcmNotificationSettings requestPermission(String appName);

  @async
  bool setAutoInitEnabled(String appName, bool enabled);

  @async
  void subscribeToTopic(String appName, String topic);

  @async
  void unsubscribeFromTopic(String appName, String topic);

  @async
  void setDeliveryMetricsExportToBigQuery(String appName, bool enabled);

  @async
  void startBackgroundIsolate(int pluginCallbackHandle, int userCallbackHandle);
}
